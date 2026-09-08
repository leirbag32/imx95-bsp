use std::collections::BTreeSet;
use std::env;
use std::fs;
use std::process;

const TAG_CONTAINER: u8 = 0x87;
const TAG_SIGNATURE_BLOCK: u8 = 0x90;
const TAG_SRK_TABLE: u8 = 0x91;
const TAG_SRK_RECORD: u8 = 0xE1;

const CONTAINER_HDR_LEN: usize = 16;
const IMG_ENTRY_LEN: usize = 128;
const CONTAINER_ALIGN: usize = 0x400;

/// Offsets the ROM looks at for the first container, per boot device.
const PRIMARY_OFFSETS: [usize; 4] = [0x0, 0x400, 0x1000, 0x8000];

// ------------------------------------------------------------------ helpers

fn rd_u16(b: &[u8], o: usize) -> u16 {
    u16::from_le_bytes([b[o], b[o + 1]])
}

fn rd_u32(b: &[u8], o: usize) -> u32 {
    u32::from_le_bytes([b[o], b[o + 1], b[o + 2], b[o + 3]])
}

fn rd_u64(b: &[u8], o: usize) -> u64 {
    let mut a = [0u8; 8];
    a.copy_from_slice(&b[o..o + 8]);
    u64::from_le_bytes(a)
}

fn img_type(v: u32) -> &'static str {
    // i.MX9 values seen in the wild. Incomplete on purpose - trust the raw
    // flags word over this table and cross-check imx-mkimage/iMX9/.
    match v & 0x0F {
        0x03 => "executable",
        0x05 => "executable (SM)",
        0x0D => "dummy/placeholder",
        0x0E => "V2X dummy",
        _ => "unknown",
    }
}

fn core_id(v: u32) -> &'static str {
    match (v >> 4) & 0x0F {
        0x01 => "Cortex-M33",
        0x02 => "Cortex-A55",
        0x03 => "ELE",
        0x04 => "Cortex-A55 (secondary)",
        0x05 => "Cortex-M7",
        0x06 => "V2X-1",
        0x07 => "V2X-2",
        _ => "unknown",
    }
}

fn hash_algo(v: u32) -> &'static str {
    match (v >> 8) & 0x07 {
        0 => "SHA256",
        1 => "SHA384",
        2 => "SHA512",
        3 => "SM3",
        _ => "unknown",
    }
}

fn srk_set(flags: u32) -> &'static str {
    match flags & 0x03 {
        0 => "none (unsigned)",
        1 => "NXP",
        2 => "OEM",
        _ => "reserved",
    }
}

/// Best-effort guess at which kind of container this is. There is no type
/// field in the header, so this reads the SRK set and the image contents.
fn container_kind(c: &Container) -> &'static str {
    let has_ele = c.images.iter().any(|i| (i.flags >> 4) & 0x0F == 0x03);
    match c.flags & 0x03 {
        1 => "ELE (NXP-signed)",
        2 => "OEM (signed)",
        _ if has_ele => "ELE (unsigned?)",
        _ => "OEM (unsigned)",
    }
}

fn human(n: u64) -> String {
    if n < 1024 {
        format!("{} B", n)
    } else if n < 1024 * 1024 {
        format!("{:.1} KiB", n as f64 / 1024.0)
    } else {
        format!("{:.1} MiB", n as f64 / (1024.0 * 1024.0))
    }
}

// ------------------------------------------------------------------- model

struct ImageEntry {
    index: usize,
    image_offset: u32,
    absolute_offset: usize,
    size: u32,
    load_address: u64,
    entry_point: u64,
    flags: u32,
    meta: u32,
    hash: Vec<u8>,
    iv: Vec<u8>,
}

struct SrkKey {
    signature_algo: u8,
    hash_algo: u8,
    curve_or_size: u8,
    flags: u8,
}

struct SignatureBlock {
    offset: usize,
    length: u16,
    srk_table_offset: u16,
    certificate_offset: u16,
    blob_offset: u16,
    signature_offset: u16,
    keys: Vec<SrkKey>,
}

struct Container {
    offset: usize,
    version: u8,
    header_length: u16,
    flags: u32,
    sw_version: u16,
    fuse_version: u8,
    num_images: u8,
    signature_block_offset: u16,
    images: Vec<ImageEntry>,
    signature_block: Option<SignatureBlock>,
    end_offset: usize,
}

// ----------------------------------------------------------------- parsing

fn parse_signature_block(buf: &[u8], off: usize) -> Option<SignatureBlock> {
    if off + 12 > buf.len() || buf[off + 3] != TAG_SIGNATURE_BLOCK {
        return None;
    }
    let length = rd_u16(buf, off + 1);
    let srk_table_offset = rd_u16(buf, off + 4);
    let certificate_offset = rd_u16(buf, off + 6);
    let blob_offset = rd_u16(buf, off + 8);
    let signature_offset = rd_u16(buf, off + 10);

    let mut keys = Vec::new();
    if srk_table_offset != 0 {
        let t = off + srk_table_offset as usize;
        if t + 4 <= buf.len() && buf[t + 3] == TAG_SRK_TABLE {
            let tlen = rd_u16(buf, t + 1) as usize;
            let mut p = t + 4;
            while p + 8 <= buf.len() && p + 8 <= t + tlen {
                if buf[p + 3] != TAG_SRK_RECORD {
                    break;
                }
                let rlen = rd_u16(buf, p + 1) as usize;
                if rlen == 0 {
                    break;
                }
                keys.push(SrkKey {
                    signature_algo: buf[p + 4],
                    hash_algo: buf[p + 5],
                    curve_or_size: buf[p + 6],
                    flags: buf[p + 7],
                });
                p += rlen;
            }
        }
    }

    Some(SignatureBlock {
        offset: off,
        length,
        srk_table_offset,
        certificate_offset,
        blob_offset,
        signature_offset,
        keys,
    })
}

fn parse_container(buf: &[u8], off: usize) -> Result<Container, String> {
    if off + CONTAINER_HDR_LEN > buf.len() {
        return Err(format!("header at {:#x} runs past end of file", off));
    }
    if buf[off + 3] != TAG_CONTAINER {
        return Err(format!(
            "no container tag at {:#x} (found {:#04x})",
            off,
            buf[off + 3]
        ));
    }

    let version = buf[off];
    let header_length = rd_u16(buf, off + 1);
    let flags = rd_u32(buf, off + 4);
    let sw_version = rd_u16(buf, off + 8);
    let fuse_version = buf[off + 10];
    let num_images = buf[off + 11];
    let signature_block_offset = rd_u16(buf, off + 12);

    if num_images > 16 {
        return Err(format!(
            "implausible image count {} at {:#x}",
            num_images, off
        ));
    }

    let mut images = Vec::new();
    let mut p = off + CONTAINER_HDR_LEN;
    for index in 0..num_images as usize {
        if p + IMG_ENTRY_LEN > buf.len() {
            return Err(format!("image entry {} runs past end of file", index));
        }
        let image_offset = rd_u32(buf, p);
        images.push(ImageEntry {
            index,
            image_offset,
            absolute_offset: off + image_offset as usize,
            size: rd_u32(buf, p + 4),
            load_address: rd_u64(buf, p + 8),
            entry_point: rd_u64(buf, p + 16),
            flags: rd_u32(buf, p + 24),
            meta: rd_u32(buf, p + 28),
            hash: buf[p + 32..p + 96].to_vec(),
            iv: buf[p + 96..p + 128].to_vec(),
        });
        p += IMG_ENTRY_LEN;
    }

    let signature_block = if signature_block_offset != 0 {
        parse_signature_block(buf, off + signature_block_offset as usize)
    } else {
        None
    };

    let mut end_offset = off + header_length as usize;
    for img in &images {
        let e = img.absolute_offset + img.size as usize;
        if e > end_offset {
            end_offset = e;
        }
    }

    Ok(Container {
        offset: off,
        version,
        header_length,
        flags,
        sw_version,
        fuse_version,
        num_images,
        signature_block_offset,
        images,
        signature_block,
        end_offset,
    })
}

fn find_containers(buf: &[u8], hint: Option<usize>) -> Vec<usize> {
    let mut found: BTreeSet<usize> = BTreeSet::new();
    let mut queue: Vec<usize> = Vec::new();

    let candidates: Vec<usize> = match hint {
        Some(h) => vec![h],
        None => PRIMARY_OFFSETS.to_vec(),
    };

    for base in candidates {
        if base + 4 <= buf.len() && buf[base + 3] == TAG_CONTAINER {
            found.insert(base);
            queue.push(base);
        }
    }

    if found.is_empty() && hint.is_none() {
        let mut p = 0usize;
        while p + 4 <= buf.len() {
            if buf[p + 3] == TAG_CONTAINER {
                found.insert(p);
                queue.push(p);
                break;
            }
            p += CONTAINER_ALIGN;
        }
    }

    while let Some(off) = queue.pop() {
        let c = match parse_container(buf, off) {
            Ok(c) => c,
            Err(_) => continue,
        };
        // Second container of a set sits right after the first header;
        // an appended set starts at the next 1 KiB boundary.
        let after_hdr = (off + c.header_length as usize + 3) & !3usize;
        let next_aligned = (c.end_offset + CONTAINER_ALIGN - 1) & !(CONTAINER_ALIGN - 1);
        for cand in [after_hdr, next_aligned] {
            if cand + 4 <= buf.len()
                && buf[cand + 3] == TAG_CONTAINER
                && !found.contains(&cand)
            {
                found.insert(cand);
                queue.push(cand);
            }
        }
    }

    found.into_iter().collect()
}

// ------------------------------------------------------------------ output

fn print_diagram(c: &Container) {
    let w = 46;
    let line = "-".repeat(w);
    println!("  +{}+", line);
    let hdr = format!(
        " container header            {:>4} bytes",
        CONTAINER_HDR_LEN
    );
    println!("  |{:<w$}|", hdr, w = w);
    println!("  +{}+", line);
    let arr = format!(
        " image array   {:>2} x 128 =    {:>4} bytes",
        c.num_images,
        c.num_images as usize * IMG_ENTRY_LEN
    );
    println!("  |{:<w$}|", arr, w = w);
    println!("  +{}+", line);
    match &c.signature_block {
        Some(sb) => {
            let s = format!(" signature block             {:>4} bytes", sb.length);
            println!("  |{:<w$}|", s, w = w);
        }
        None => println!("  |{:<w$}|", " signature block             (none)", w = w),
    }
    println!("  +{}+", line);
    for img in &c.images {
        let s = format!(
            " image {}  {:<14} {:>9}",
            img.index,
            core_id(img.flags),
            human(img.size as u64)
        );
        println!("  |{:<w$}|", s, w = w);
    }
    println!("  +{}+", line);
}

fn print_container(c: &Container, show_hash: bool) {
    println!("{}", "=".repeat(74));
    println!(
        "AHAB container @ {:#010x}   kind: {}",
        c.offset,
        container_kind(c)
    );
    println!("{}", "=".repeat(74));
    println!("  version              : {}", c.version);
    println!("  header length        : {} bytes", c.header_length);
    println!("  flags                : {:#010x}", c.flags);
    println!("    SRK set            : {}", srk_set(c.flags));
    println!("    SRK index          : {}", (c.flags >> 4) & 0x03);
    println!("    revoked SRK mask   : {:#x}", (c.flags >> 8) & 0x0F);
    println!("  SW version           : {}", c.sw_version);
    println!("  fuse version         : {:#04x}", c.fuse_version);
    println!("  images               : {}", c.num_images);
    println!(
        "  sig block offset     : {:#x}{}",
        c.signature_block_offset,
        if c.signature_block_offset == 0 {
            "  (unsigned)"
        } else {
            ""
        }
    );
    println!();
    print_diagram(c);
    println!();

    for img in &c.images {
        println!("  --- image {} ---", img.index);
        println!("    type             : {}", img_type(img.flags));
        println!("    core             : {}", core_id(img.flags));
        println!(
            "    offset in cont.  : {:#010x}   (file {:#010x})",
            img.image_offset, img.absolute_offset
        );
        println!(
            "    size             : {:#010x}   ({})",
            img.size,
            human(img.size as u64)
        );
        println!("    load address     : {:#018x}", img.load_address);
        print!("    entry point      : {:#018x}", img.entry_point);
        if img.entry_point & 1 == 1 {
            print!("   (Thumb bit set)");
        }
        println!();
        println!("    flags            : {:#010x}", img.flags);
        println!("    hash algo        : {}", hash_algo(img.flags));
        println!(
            "    encrypted        : {}",
            if img.flags & (1 << 11) != 0 { "yes" } else { "no" }
        );
        println!("    meta             : {:#010x}", img.meta);
        if show_hash {
            let h: String = img.hash.iter().map(|b| format!("{:02x}", b)).collect();
            let v: String = img.iv.iter().map(|b| format!("{:02x}", b)).collect();
            println!("    hash             : {}", h);
            println!("    iv               : {}", v);
        }
        println!();
    }

    if let Some(sb) = &c.signature_block {
        println!("  --- signature block @ {:#010x} ---", sb.offset);
        println!("    length           : {}", sb.length);
        println!("    srk table offset : {:#x}", sb.srk_table_offset);
        println!("    certificate off  : {:#x}", sb.certificate_offset);
        println!("    blob offset      : {:#x}", sb.blob_offset);
        println!("    signature offset : {:#x}", sb.signature_offset);
        for (i, k) in sb.keys.iter().enumerate() {
            println!(
                "      key {}: sig_algo={:#04x} hash={:#04x} curve/size={:#04x} ca={}",
                i,
                k.signature_algo,
                k.hash_algo,
                k.curve_or_size,
                k.flags & 0x80 != 0
            );
        }
        println!();
    }
}

fn usage() -> ! {
    eprintln!("usage: ahab-dump <flash.bin> [--offset 0x8000] [--hash]");
    process::exit(2);
}

fn main() {
    let args: Vec<String> = env::args().skip(1).collect();
    if args.is_empty() {
        usage();
    }

    let mut path: Option<String> = None;
    let mut hint: Option<usize> = None;
    let mut show_hash = false;

    let mut i = 0;
    while i < args.len() {
        match args[i].as_str() {
            "--hash" => show_hash = true,
            "--offset" => {
                i += 1;
                if i >= args.len() {
                    usage();
                }
                let s = args[i].trim_start_matches("0x");
                match usize::from_str_radix(s, if args[i].starts_with("0x") { 16 } else { 10 }) {
                    Ok(v) => hint = Some(v),
                    Err(_) => usage(),
                }
            }
            "-h" | "--help" => usage(),
            other => {
                if path.is_some() {
                    usage();
                }
                path = Some(other.to_string());
            }
        }
        i += 1;
    }

    let path = match path {
        Some(p) => p,
        None => usage(),
    };

    let buf = match fs::read(&path) {
        Ok(b) => b,
        Err(e) => {
            eprintln!("cannot read {}: {}", path, e);
            process::exit(1);
        }
    };

    let offsets = find_containers(&buf, hint);
    if offsets.is_empty() {
        eprintln!(
            "No AHAB container found. Wrong file, or wrong --offset for the \
             boot device (SD/eMMC = 0x8000, FlexSPI NOR = 0x1000)."
        );
        process::exit(1);
    }

    println!("file: {}   ({})\n", path, human(buf.len() as u64));

    let mut containers = Vec::new();
    for off in offsets {
        match parse_container(&buf, off) {
            Ok(c) => containers.push(c),
            Err(e) => eprintln!("skipping {:#x}: {}", off, e),
        }
    }

    for c in &containers {
        print_container(c, show_hash);
    }

    let last_end = containers.iter().map(|c| c.end_offset).max().unwrap_or(0);
    println!("{}", "-".repeat(74));
    println!(
        "{} container(s). Last image ends at {:#010x}; file is {:#010x} bytes.",
        containers.len(),
        last_end,
        buf.len()
    );
    if containers.len() < 2 {
        println!(
            "Only one container found - if this is meant to be a full boot \
             image, the ATF/U-Boot container was not appended."
        );
    }
}

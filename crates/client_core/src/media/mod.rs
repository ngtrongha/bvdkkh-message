use crate::api::FileChunkPlan;
use sha2::{Digest, Sha256};
use std::fs::File;
use std::io::{self, Read};

const STREAM_BUFFER_SIZE: usize = 64 * 1024;

pub fn sha256_file_hex(path: &str) -> io::Result<String> {
    let mut file = File::open(path)?;
    let mut hasher = Sha256::new();
    let mut buf = vec![0u8; STREAM_BUFFER_SIZE];

    loop {
        let read = file.read(&mut buf)?;
        if read == 0 {
            break;
        }
        hasher.update(&buf[..read]);
    }

    Ok(hex::encode(hasher.finalize()))
}

pub fn build_chunk_plan(total_size: u64, chunk_size: u64) -> Vec<FileChunkPlan> {
    if total_size == 0 || chunk_size == 0 {
        return Vec::new();
    }
    let mut chunks = Vec::new();
    let mut offset = 0u64;
    let mut index = 0u32;

    while offset < total_size {
        let remaining = total_size - offset;
        let length = remaining.min(chunk_size);
        chunks.push(FileChunkPlan {
            index,
            offset,
            length,
        });
        offset += length;
        index += 1;
    }

    chunks
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::io::Write;

    #[test]
    fn builds_exact_chunk_plan() {
        let plan = build_chunk_plan(10, 4);
        assert_eq!(plan.len(), 3);
        assert_eq!(
            plan[0],
            FileChunkPlan {
                index: 0,
                offset: 0,
                length: 4
            }
        );
        assert_eq!(
            plan[2],
            FileChunkPlan {
                index: 2,
                offset: 8,
                length: 2
            }
        );
        assert!(build_chunk_plan(0, 4).is_empty());
        assert!(build_chunk_plan(10, 0).is_empty());
    }

    #[test]
    fn streams_sha256_correctly() {
        let mut path = std::env::temp_dir();
        path.push("bvdkkh_sha256_test.bin");
        {
            let mut f = File::create(&path).expect("create temp file");
            f.write_all(b"abc").expect("write test bytes");
        }
        let digest = sha256_file_hex(path.to_str().expect("utf8 path")).expect("hash");
        let _ = std::fs::remove_file(&path);
        assert_eq!(
            digest,
            "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"
        );
    }
}

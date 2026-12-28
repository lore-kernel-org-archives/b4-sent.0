From: Peder Bergan <peder.bergan@gmail.com>
Subject: [PATCH v2 0/2] null_blk: reduce work under the storage lock
Date: Mon, 28 Dec 2026 23:36:35 +0100
Message-Id: <20261228-submit-null-blk-storage-efficiency-v2-0-23a999e942fa@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAHPkMmsC/5WOwQ6CMBBEf8X07CoUEfHkfxgP7bKVVSimRQIh/
 LstJt49vsnkzczCk2Py4ryZhaOBPXc2gNxuBNbK3gm4CixkIo+pTErwb91yD/bdNKCbJ/i+cyr
 UyBhGJosTKCykzssiI8xFEL0cGR7Xkevty8HyIOyjOTa08gTaKYt1jCLufwuWxh4qQnmK1Zrj4
 rQeHtKo/OvbkEICBtWxKorqdMjM5d4qbnbYteK2LMsHvAB3KxEBAAA=
X-Change-ID: 20261209-submit-null-blk-storage-efficiency-ac72b5973ec5
To: Jens Axboe <axboe@kernel.dk>
Cc: linux-block@vger.kernel.org, Nilay Vaish <nilayvaish@google.com>, 
 Christoph Hellwig <hch@infradead.org>, Chung-Wei Lan <zwwe1f@gmail.com>, 
 Bin Luo <luob87709@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798497398; l=1481;
 i=peder.bergan@gmail.com; s=kernel-contributions; h=from:subject:message-id;
 bh=58PlXuytVxXXKx1PYvXhrp9GPKwuI4VF7UYNpTpr33Q=;
 b=3iRT9vJ+Hxa6IgxgCY/J7vohXvLUEPHvEFhZTM4DWdkoYKZCpHaDcOZXpVT7rWt2Q3fmUu2EP
 My8S0UW6pJyBHA1x/Y63hWj0o0+5oYIOgPLDBBn6cWkBd2sTiXO1auJ
X-Developer-Key: i=peder.bergan@gmail.com; a=ed25519;
 pk=39790pn1YZCulHBoUG1uiQI1Hm01EvhBEa2zVrS/yN0=
X-Endpoint-Received: by B4 Relay for peder.bergan@gmail.com/kernel-contributions with auth_id=1395
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

For uncached memory-backed devices with 512-byte logical blocks,
skip holes during discard and copy full backing pages in one go.

In ten paired runs, a sparse 512 MiB discard with six written
sectors took 0.61 ms instead of 3.47 ms, including blkdiscard
startup. A dense 16 MiB discard took 16% less time.

With three 127 KiB writers and a 4 KiB reader at saturation,
patch 2 raised write IOPS by 95% and cut read p99 by 41%
(median paired changes). Single-sector writes took 1.4% longer.
Results with 4 KiB logical blocks or caching varied across runs.

---
Changes in v2:
- Rebase on for-next after the XArray conversion and Chung-Wei
  Lan's fix for unaligned I/O.
- Use xa_for_each_range() for discard. Batch only aligned full
  pages and require all sectors to be valid on read.

I checked unaligned direct I/O, including flush and FUA, with
logical blocks from 512 bytes to 4 KiB.

Link to v1: https://lore.kernel.org/r/20261209-submit-null-blk-storage-efficiency-v1-0-fca6d77d843f@gmail.com

---
Peder Bergan (2):
      null_blk: skip holes in uncached discards
      null_blk: batch uncached I/O to full backing pages

 drivers/block/null_blk/main.c | 69 ++++++++++++++++++++++++++++++++++++-------
 1 file changed, 58 insertions(+), 11 deletions(-)
---
base-commit: 8671fbc7b872f0f1c7d3c450b58a0fd61b6c427c
change-id: 20261209-submit-null-blk-storage-efficiency-ac72b5973ec5

Best regards,
--  
Peder Bergan <peder.bergan@gmail.com>


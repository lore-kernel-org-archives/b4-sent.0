From: Peder Bergan <peder.bergan@gmail.com>
Date: Mon, 30 Nov 2026 12:04:47 +0100
Subject: [PATCH RFC v2 1/2] block: rnull: stop zero-filling at the backing
 page boundary
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261130-fix-rnull-memory-backed-correctness-v2-1-250755ece813@gmail.com>
References: <20261130-fix-rnull-memory-backed-correctness-v2-0-250755ece813@gmail.com>
In-Reply-To: <20261130-fix-rnull-memory-backed-correctness-v2-0-250755ece813@gmail.com>
To: Andreas Hindborg <a.hindborg@kernel.org>, Jens Axboe <axboe@kernel.dk>
Cc: Boqun Feng <boqun@kernel.org>, linux-block@vger.kernel.org, 
 rust-for-linux@vger.kernel.org, linux-kernel@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796036695; l=2529;
 i=peder.bergan@gmail.com; s=kernel-contributions; h=from:subject:message-id;
 bh=KRAlJYUX9NClhycgT/B75DPxqAC+Nkf+JHn37pCQwq4=;
 b=+6+mqhosO7pY6+Q5WLnlyqfzg+MfXI8/73MlDGW50lTPs+fL8nBZU7X9ldloKzVPXcaJekVt5
 gRI7Qw0JTNhApoSUYb4MqzxPKzhhzrqHkVPEDi1elWqxsTHlmcINRDJ
X-Developer-Key: i=peder.bergan@gmail.com; a=ed25519;
 pk=39790pn1YZCulHBoUG1uiQI1Hm01EvhBEa2zVrS/yN0=
X-Endpoint-Received: by B4 Relay for peder.bergan@gmail.com/kernel-contributions with auth_id=1395
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A sector-aligned read can start in an unwritten backing page and
continue into a resident page within the same bio segment. Filling
the segment page with zeroes can overwrite the part of the read
that should have come from the resident page.

Limit zero-filling to the current backing page, then look up the
next page. Advance the storage position by the sectors copied.

Fixes: 15484843cc92 ("block: rnull: add memory backing")
Signed-off-by: Peder Bergan <peder.bergan@gmail.com>
---
 drivers/block/rnull/rnull.rs | 27 +++++++++++++--------------
 1 file changed, 13 insertions(+), 14 deletions(-)

diff --git a/drivers/block/rnull/rnull.rs b/drivers/block/rnull/rnull.rs
index 9f99fe46826a1..0ce1c27b53db6 100644
--- a/drivers/block/rnull/rnull.rs
+++ b/drivers/block/rnull/rnull.rs
@@ -705,21 +705,20 @@ fn read<'a, 'b, 'c>(
         let access = self.storage.access(tree_guard, None);
 
         while !segment.at_end() {
-            let page = access.get_read_page(sector);
-
-            match page {
-                Some(page) => {
-                    // CAST: Page offset always fits in 32 bits.
-                    let page_offset = ((sector & u64::from(block::PAGE_SECTOR_MASK))
-                        << block::SECTOR_SHIFT) as usize;
-
-                    // CAST: Casting from `usize` to `u64` never overflows.
-                    sector += segment.write(&page.page().as_slice()[page_offset..]) as u64
-                        >> block::SECTOR_SHIFT;
+            // CAST: Page offset always fits in 32 bits.
+            let page_offset =
+                ((sector & u64::from(block::PAGE_SECTOR_MASK)) << SECTOR_SHIFT) as usize;
+            let page_remaining = PAGE_SIZE - page_offset;
+            let copied = match access.get_read_page(sector) {
+                Some(page) => segment.write(&page.page().as_slice()[page_offset..]),
+                None if segment.len() as usize > page_remaining => {
+                    static ZEROES: [u8; PAGE_SIZE] = [0; PAGE_SIZE];
+                    segment.write(&ZEROES[..page_remaining])
                 }
-                // CAST: Casting from `usize` to `u64` never overflows.
-                None => sector += bytes_to_sectors(segment.zero_page() as u64),
-            }
+                None => segment.zero_page(),
+            };
+            // CAST: A segment copy is no larger than a page.
+            sector += (copied as u64) >> SECTOR_SHIFT;
         }
 
         Ok(())

-- 
2.56.1


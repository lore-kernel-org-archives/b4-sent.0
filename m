From: Pavee Zheng <pavee.zheng@gmail.com>
Date: Thu, 17 Dec 2026 22:32:28 +0800
Subject: [PATCH] mm/migrate_device: skip migration when dst is compound and
 src is not
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261217-patch-fix-mm-migrate-device-compound-mismatch-v1-1-c1782910e1e7@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWN2wrCMBBEf6XsswsmQlL8FfEhJmu7Qi4kqQil/
 95tfTzDnJkVGlWmBvdhhUpfbpyTgLoM4GeXJkIOwqCv2iitLBbX/Yxv/mGMGHmqrhMGMT2hz7H
 kJQXJWzx71gaj9U0ZM44gm6WSqOff4/nntrw+5PtxAtu2AwUpzKaRAAAA
X-Change-ID: 20261217-patch-fix-mm-migrate-device-compound-mismatch-77d622316688
To: Andrew Morton <akpm@linux-foundation.org>, 
 David Hildenbrand <david@kernel.org>
Cc: Alistair Popple <apopple@nvidia.com>, Balbir Singh <balbirs@nvidia.com>, 
 Byungchul Park <byungchul@sk.com>, Gregory Price <gourry@gourry.net>, 
 Joshua Hahn <joshua.hahnjy@gmail.com>, 
 Matthew Brost <matthew.brost@intel.com>, 
 Ying Huang <ying.huang@linux.alibaba.com>, Zi Yan <ziy@nvidia.com>, 
 linux-mm@kvack.org, linux-kernel@vger.kernel.org, 
 Pavee Zheng <pavee.zheng@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797517980; l=3066;
 i=pavee.zheng@gmail.com; s=20261203; h=from:subject:message-id;
 bh=VoM9ScKaVvsFvnKEs2kfuFnK+9H7xt8zOK4AaqeULCc=;
 b=4dXAIraoYFTSfAbv5A/0nlAhh8HbgzC4hBWChlhxFgsyvklVKOty/QBK6mKi7Lmgtmz6BtBTp
 nrmHUWXMKtnDHmMWELj97KyUC5QErfqCAkotpz/mHMxcHzSITxwXDlc
X-Developer-Key: i=pavee.zheng@gmail.com; a=ed25519;
 pk=tKWX/JHvHgKJscWsVefc3+t39eSysVDI8/ZkQl1Rlyo=
X-Endpoint-Received: by B4 Relay for pavee.zheng@gmail.com/20261203 with auth_id=1729
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When __migrate_device_pages() sees a destination entry with
MIGRATE_PFN_COMPOUND set and a source entry without it, it clears
MIGRATE_PFN_MIGRATE to abort migration of that entry, but does not
jump to the next label.

Execution therefore falls through to folio_migrate_mapping() and
folio_migrate_flags() with an order-0 source folio and a compound
destination folio. With CONFIG_MEMCG and CONFIG_DEBUG_VM enabled,
mem_cgroup_migrate() triggers
VM_BUG_ON_FOLIO(folio_nr_pages(old) != folio_nr_pages(new), new).
Otherwise, folio_migrate_mapping() copies the anonymous mapping to the
compound destination without accounting MTHP_STAT_NR_ANON and
mem_cgroup_migrate() moves the single-page charge onto the compound
destination while clearing the source folio's memcg_data. Because
MIGRATE_PFN_MIGRATE was cleared, __migrate_device_finalize() then frees
the destination folio (uncharging a full compound folio and decrementing
MTHP_STAT_NR_ANON) and restores the source folio with its memcg_data
cleared.

This mismatch can be reached in nouveau_dmem_migrate_to_ram(), which
caches order = folio_order(sfolio) before calling migrate_vma_setup().
If a concurrent partial madvise(MADV_DONTNEED) splits the device-private
PMD after do_huge_pmd_device_private() drops the PMD lock,
migrate_vma_setup() splits the source folio and populates an order-0
src entry without MIGRATE_PFN_COMPOUND, while
nouveau_dmem_migrate_to_ram() still allocates a compound destination
folio and sets MIGRATE_PFN_COMPOUND on dst[0].

Jump to next after clearing MIGRATE_PFN_MIGRATE so the mismatched entry
is skipped (with nr already 1) and __migrate_device_finalize() cleanly
unlocks and puts the untouched destination folio while restoring the
source folio.

Fixes: a30b48bf1b24 ("mm/migrate_device: implement THP migration of zone device pages")
Cc: stable@vger.kernel.org
Signed-off-by: Pavee Zheng <pavee.zheng@gmail.com>
---
This analysis and patch draft were prepared with the assistance of an AI
coding assistant.

Compile-tested on arm64 (Debian GCC 12.2.0, defconfig with
CONFIG_ZONE_DEVICE=y, CONFIG_DEVICE_PRIVATE=y,
CONFIG_TRANSPARENT_HUGEPAGE=y, CONFIG_MEMCG=y, and CONFIG_DEBUG_VM=y)
via "make W=1 mm/migrate_device.o" (0 errors, 0 warnings), and checked
with scripts/checkpatch.pl --strict. A full kernel build and
runtime/GPU/HMM testing were not performed.
---
 mm/migrate_device.c | 1 +
 1 file changed, 1 insertion(+)

diff --git a/mm/migrate_device.c b/mm/migrate_device.c
index b4660eeb975a..8b6396b666ec 100644
--- a/mm/migrate_device.c
+++ b/mm/migrate_device.c
@@ -1223,6 +1223,7 @@ static void __migrate_device_pages(unsigned long *src_pfns,
 				(dst_pfns[i] & MIGRATE_PFN_COMPOUND) &&
 				!(src_pfns[i] & MIGRATE_PFN_COMPOUND)) {
 				src_pfns[i] &= ~MIGRATE_PFN_MIGRATE;
+				goto next;
 			}
 		}
 

---
base-commit: 273b0eaade4d9d8e93378f7397f45073de6f30c8
change-id: 20261217-patch-fix-mm-migrate-device-compound-mismatch-77d622316688

Best regards,
--  
Pavee Zheng <pavee.zheng@gmail.com>


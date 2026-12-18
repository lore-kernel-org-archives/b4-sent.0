From: Peder Bergan <peder.bergan@gmail.com>
Date: Fri, 18 Dec 2026 20:58:22 +0100
Subject: [PATCH] gpu: nova-core: mm: prepare one path per leaf page table
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261218-perf-nova-pt-prepare-v1-1-9802a38b1cc1@gmail.com>
X-B4-Tracking: v=1; b=H4sIAF2QJWsC/zWMwQqDMBBEf0X23KUmB6v9ldLDJllrCo1hE0UQ/
 92kpbd5w8zbIbF4TnBvdhBeffJzKKAuDdiJwovRu8KgW90prXqMLCOGeSWMGaNwJGG8GTU4arn
 r3QDlWvrRb1/t4/njtJg321xddWEoMRqhYKdaOfmgLClf/wEDbxmO4wRFdA6/oQAAAA==
X-Change-ID: 20261218-perf-nova-pt-prepare-7b19da0e68d9
To: Danilo Krummrich <dakr@kernel.org>, 
 Alexandre Courbot <acourbot@nvidia.com>
Cc: Alice Ryhl <aliceryhl@google.com>, David Airlie <airlied@gmail.com>, 
 Simona Vetter <simona@ffwll.ch>, Gary Guo <gary@garyguo.net>, 
 nova-gpu@lists.linux.dev, dri-devel@lists.freedesktop.org, 
 rust-for-linux@vger.kernel.org, linux-kernel@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797623906; l=3956;
 i=peder.bergan@gmail.com; s=kernel-contributions; h=from:subject:message-id;
 bh=gOtwaqyi1BvbyyoKi0ykiVOR7z/++vJkX/1TOaNJoBA=;
 b=F7J2AOv9ueu7TI09Wa/arobnwKS5tnnN3ss3tyCyvNx7+PvuwoZXktOQeSTemzU5XF6kBC3eT
 gVVrKClJnpODW8yUTZ+9Q0doNBrKvSHFcUbAaST0Pp0bNOB1zD/l0GX
X-Developer-Key: i=peder.bergan@gmail.com; a=ed25519;
 pk=39790pn1YZCulHBoUG1uiQI1Hm01EvhBEa2zVrS/yN0=
X-Endpoint-Received: by B4 Relay for peder.bergan@gmail.com/kernel-contributions with auth_id=1395
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Preparing a mapping walks the page directory hierarchy for each
virtual page. Each walk takes the PRAMIN lock and reads the directory
entries, even when the previous page used the same path.

All PTEs in a leaf table share the same directory entries. Prepare
the path for the first page in the range and advance to the next
leaf boundary after each call. This also covers ranges that start
partway through a table.

For the 16 KiB block in the BAR1 self-test, mapping within one leaf
reduces calls to ensure_single_pte_path() from four to one (75%).
For a 2 MiB mapping aligned to a leaf boundary, the count drops from
512 to one (99.8%). Missing directories still trigger retries within
each call.

Signed-off-by: Peder Bergan <peder.bergan@gmail.com>
---
I built nova-core with and without CONFIG_NOVA_CORE_SELFTESTS and
compared the old and new traversal loops in a standalone Rust test.
I haven't tested this on hardware.

OpenAI Codex assisted with coding and testing.
---
 drivers/gpu/nova-core/mm/pagetable/map.rs | 17 ++++++++++-------
 drivers/gpu/nova-core/mm/vmm.rs           |  4 ++--
 2 files changed, 12 insertions(+), 9 deletions(-)

diff --git a/drivers/gpu/nova-core/mm/pagetable/map.rs b/drivers/gpu/nova-core/mm/pagetable/map.rs
index 3a2a96ab40b8cb..b3a1ad2f310b7a 100644
--- a/drivers/gpu/nova-core/mm/pagetable/map.rs
+++ b/drivers/gpu/nova-core/mm/pagetable/map.rs
@@ -160,8 +160,7 @@ fn ensure_single_pte_path(
 
     /// Prepare page table resources for mapping `num_pages` pages starting at `vfn_start`.
     ///
-    /// Reserves capacity in `page_table_allocs`, then walks the hierarchy
-    /// per-VFN to prepare pages for all missing PDEs.
+    /// Reserves capacity in `page_table_allocs`, then prepares pages for missing PDEs.
     pub(super) fn prepare_map(
         &self,
         mm: &GpuMm<'_>,
@@ -175,11 +174,15 @@ pub(super) fn prepare_map(
         let pt_upper_bound = M::pt_pages_upper_bound(num_pages);
         page_table_allocs.reserve(pt_upper_bound, GFP_KERNEL)?;
 
-        // Walk the hierarchy per-VFN to prepare pages for all missing PDEs.
-        for i in 0..num_pages {
-            let i_u64: u64 = i.into_safe_cast();
-            let vfn = Vfn::new(vfn_start.raw() + i_u64);
-            self.ensure_single_pte_path(mm, vfn, pt_pages)?;
+        // All PTEs in a leaf table share the same PDEs. Walk once per table,
+        // accounting for a range that starts partway through the first one.
+        let entries: u64 = M::entries_per_page(M::PTE_LEVEL).into_safe_cast();
+        let num_pages: u64 = num_pages.into_safe_cast();
+        let mut vfn = vfn_start.raw();
+        let end = vfn + num_pages;
+        while vfn < end {
+            self.ensure_single_pte_path(mm, Vfn::new(vfn), pt_pages)?;
+            vfn += entries - vfn % entries;
         }
         Ok(())
     }
diff --git a/drivers/gpu/nova-core/mm/vmm.rs b/drivers/gpu/nova-core/mm/vmm.rs
index 16f4ee54f3a357..2bedc7173ad8fd 100644
--- a/drivers/gpu/nova-core/mm/vmm.rs
+++ b/drivers/gpu/nova-core/mm/vmm.rs
@@ -214,8 +214,8 @@ pub(super) fn read_mapping(&self, mm: &GpuMm<'_>, vfn: Vfn) -> Result<Option<Pfn
 
     /// Prepare resources for mapping `num_pages` pages.
     ///
-    /// Allocates a contiguous VA range, then walks the hierarchy per-VFN to prepare pages
-    /// for all missing PDEs. Returns a [`PreparedMapping`] with the VA allocation.
+    /// Allocates a contiguous VA range, then prepares the page tables covering it.
+    /// Returns a [`PreparedMapping`] with the VA allocation.
     ///
     /// If `va_range` is not `None`, the VA range is constrained to the given range. Safe
     /// to call outside the fence signalling critical path.

---
base-commit: 4c6c8016103647fb3e65f99e79c089ada317940a
change-id: 20261218-perf-nova-pt-prepare-7b19da0e68d9

Best regards,
--  
Peder Bergan <peder.bergan@gmail.com>


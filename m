From: Suyuan Wang <shyckless@gmail.com>
Date: Mon, 28 Dec 2026 02:34:47 +0000
Subject: [PATCH] drm/amdkfd: Zero the system pages when migrating from VRAM
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261228-amdkfd-zero-page-v1-1-a301bb9bb386@gmail.com>
X-B4-Tracking: v=1; b=H4sIAMbKMWsC/yXMyw5AMBCF4VeRWWuiTYl6FbFodTDEJS0ixLsrl
 l9Ozn+BR0fooYgucLiTp3kK4HEEdaenFhnZYBCJyLgQOdOjHRrLTnQzW3TYJc+MTpUyVioIt8V
 hQ8eXLKvffjM91uvbgft+AAirZ850AAAA
X-Change-ID: 20261228-amdkfd-zero-page-416ba599bd49
To: alexander.deucher@amd.com, Felix.Kuehling@amd.com
Cc: dri-devel@lists.freedesktop.org, simona@ffwll.ch, 
 christian.koenig@amd.com, airlied@gmail.com, amd-gfx@lists.freedesktop.org, 
 linux-kernel@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798425287; l=2770;
 i=shyckless@gmail.com; s=default; h=from:subject:message-id;
 bh=Ftq8sioxm62POFj93wl6BDONy+KaQdwkHdahg41+fhY=;
 b=k4NNF8N1bwHzIrjXN4EU223zp92U3OkPJt9TsRqIPLLSKx14GttUaiQdGJI5/h/TrPuseawzr
 /RL2lEYAkAJABABsj6AUAIaZt6e2Bf0AuTIuK9isvz3BdvigMZv0G92
X-Developer-Key: i=shyckless@gmail.com; a=ed25519;
 pk=pMtccVGiWES3bV+7YBFuBclkvq2n2HBHQ5azaBrK2lY=
X-Endpoint-Received: by B4 Relay for shyckless@gmail.com/default with auth_id=1498
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Suyuan Wang <stevewong@hust.edu.cn>

svm_migrate_get_sys_page() allocates the destination pages for a VRAM to
RAM migration with GFP_HIGHUSER, so they still hold their old contents
until the SDMA copy has overwritten them.

The copy can fail. When a GPU reset cancels the SDMA job, its fence is
signalled with an error. svm_migrate_copy_done() only calls
dma_fence_wait(), which returns 0 in this case as well, and
svm_migrate_vma_to_ram() ignores the return value anyway. The page is
then mapped into the process with whatever data it held before, which
may belong to another process or to the kernel, unless init_on_alloc is
enabled.

Allocate the pages with __GFP_ZERO, so that any part of a page that the
copy did not overwrite contains zeroes instead of stale data. This does
not recover the data that a failed copy loses. Commit 835745a377a4
("nouveau/dmem: Fix vulnerability in migrate_to_ram upon copy error")
fixed the same problem in nouveau this way.

Found with a static analysis tool and checked by hand.

Fixes: 48ff079b28d8 ("drm/amdkfd: HMM migrate vram to ram")
Cc: stable@vger.kernel.org
Reported-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Suyuan Wang <stevewong@hust.edu.cn>
---
Not tested on a real GPU, as I don't have the hardware. I also have not
measured the performance impact of zeroing the destination pages.

I tested kfd_migrate.c with and without this patch in QEMU, with stubs
for the amdgpu and kfd functions it calls, by migrating 2048 pages to
VRAM and back:

                          before               after
  copy done               data correct         data correct
  copy skipped (stub)     1019 pages with      all pages zero
                          stale data from
                          another process

The test code is available to the maintainers on request.

I chose __GFP_ZERO over checking the fence because migrate_vma_pages()
has already run when svm_migrate_copy_done() is called, and because only
the fence of the last chunk is kept when the copy is split.
---
 drivers/gpu/drm/amd/amdkfd/kfd_migrate.c | 6 +++++-
 1 file changed, 5 insertions(+), 1 deletion(-)

diff --git a/drivers/gpu/drm/amd/amdkfd/kfd_migrate.c b/drivers/gpu/drm/amd/amdkfd/kfd_migrate.c
index 3c994f2b380b..1ad4928c5b81 100644
--- a/drivers/gpu/drm/amd/amdkfd/kfd_migrate.c
+++ b/drivers/gpu/drm/amd/amdkfd/kfd_migrate.c
@@ -254,7 +254,11 @@ svm_migrate_get_sys_page(struct vm_area_struct *vma, unsigned long addr)
 {
 	struct page *page;
 
-	page = alloc_page_vma(GFP_HIGHUSER, vma, addr);
+	/*
+	 * Zero the destination page so that a failed SDMA copy cannot
+	 * expose its previous contents.
+	 */
+	page = alloc_page_vma(GFP_HIGHUSER | __GFP_ZERO, vma, addr);
 	if (page)
 		lock_page(page);
 




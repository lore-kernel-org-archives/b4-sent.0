From: Suyuan Wang <shyckless@gmail.com>
Date: Sat, 26 Dec 2026 07:11:43 +0000
Subject: [PATCH] drm/etnaviv: Reject copy-on-write mappings of native GEM
 objects
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261226-etnaviv-cow-v1-1-0d4474ddeeb0@gmail.com>
X-B4-Tracking: v=1; b=H4sIAK5oL2sC/yXMQQ5AMBBA0avIrDVhSBeuIhZag7FopaUkTe+uW
 L7F/xE8OSYPXRHBUWDP1mTUZQF6Hc1CgqdswApljSgFHWYMHIS2l1BSYaOpbecGIRe7o5nv79Y
 Pv/2pNtLHu4CUHkn7E5hvAAAA
X-Change-ID: 20261226-etnaviv-cow-b6b23ce44f32
To: l.stach@pengutronix.de
Cc: linux+etnaviv@armlinux.org.uk, etnaviv@lists.freedesktop.org, 
 linux-kernel@vger.kernel.org, christian.gmeiner@gmail.com, simona@ffwll.ch, 
 airlied@gmail.com, dri-devel@lists.freedesktop.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798269103; l=1636;
 i=shyckless@gmail.com; s=default; h=from:subject:message-id;
 bh=/qCkXrohkU8dGHBRiynuIlDCe8giygQB+QjSz4lpDXg=;
 b=zA3DGf4eocsBYEnDvlCYQxdazrDDPlTnHlST8TqqQFI77+ZVAsng82Vga/bEYATnNuB//TuUX
 B8Y8VuNGcCnDJq/bDumzFPMAwN9W9UNrRgY0tJc3w67Bgyn+lGBCSPK
X-Developer-Key: i=shyckless@gmail.com; a=ed25519;
 pk=pMtccVGiWES3bV+7YBFuBclkvq2n2HBHQ5azaBrK2lY=
X-Endpoint-Received: by B4 Relay for shyckless@gmail.com/default with auth_id=1498
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Suyuan Wang <stevewong@hust.edu.cn>

etnaviv_gem_mmap_obj() sets VM_PFNMAP, and etnaviv_gem_fault()
inserts PFNs with vmf_insert_pfn(). However, the mmap callback does
not reject copy-on-write mappings, which vmf_insert_pfn_prot() does
not support with VM_PFNMAP:

	BUG_ON((vma->vm_flags & VM_PFNMAP) && vma_is_cow_mapping(vma));

So a page fault on a private mapping of a native GEM object can hit
this BUG_ON().

Reject copy-on-write mappings with -EINVAL before setting VM_PFNMAP,
as drm_gem_shmem_mmap() does since commit 39bc27bd6880
("drm/shmem-helper: Fix BUG_ON() on mmap(PROT_WRITE, MAP_PRIVATE)").
Userptr objects can't be mapped, and imported dma-bufs are mapped by
the exporter, so they are not affected.

Found with a static analysis tool and checked by hand.

Fixes: a3b4c2f9b039 ("drm/etnaviv: switch to PFN mappings")
Cc: stable@vger.kernel.org
Reported-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Suyuan Wang <stevewong@hust.edu.cn>
---
Compile tested only (arm64, W=1). I don't have the hardware, so I have
not run it.
---
 drivers/gpu/drm/etnaviv/etnaviv_gem.c | 3 +++
 1 file changed, 3 insertions(+)

diff --git a/drivers/gpu/drm/etnaviv/etnaviv_gem.c b/drivers/gpu/drm/etnaviv/etnaviv_gem.c
index f9c8b7b2bfc7..3744487b2be0 100644
--- a/drivers/gpu/drm/etnaviv/etnaviv_gem.c
+++ b/drivers/gpu/drm/etnaviv/etnaviv_gem.c
@@ -131,6 +131,9 @@ static int etnaviv_gem_mmap_obj(struct etnaviv_gem_object *etnaviv_obj,
 {
 	pgprot_t vm_page_prot;
 
+	if (vma_is_cow_mapping(vma))
+		return -EINVAL;
+
 	vm_flags_set(vma, VM_PFNMAP | VM_DONTEXPAND | VM_DONTDUMP);
 
 	vm_page_prot = vma_get_page_prot(vma);




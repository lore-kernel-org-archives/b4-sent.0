From: Suyuan Wang <shyckless@gmail.com>
Date: Fri, 25 Dec 2026 04:22:23 +0000
Subject: [PATCH] drm/msm: Reject copy-on-write mappings of native GEM
 objects
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261225-msm-cow-v1-1-dc374c7bf8e5@gmail.com>
X-B4-Tracking: v=1; b=H4sIAH7vLWsC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDIyNT3dziXN3k/HLdJFNjgzRLY8sUS4M0JaDqgqLUtMwKsEnRsRB+cWl
 SVmpyCUi7Um0tAG7ay+1rAAAA
X-Change-ID: 20261225-msm-cow-b530f939d90f
To: lumag@kernel.org, robin.clark@oss.qualcomm.com
Cc: konradybcio@kernel.org, jesszhan0024@gmail.com, 
 freedreno@lists.freedesktop.org, linux-arm-msm@vger.kernel.org, 
 abhinav.kumar@linux.dev, linux-kernel@vger.kernel.org, 
 dri-devel@lists.freedesktop.org, akhilpo@oss.qualcomm.com, simona@ffwll.ch, 
 marijn.suijten@somainline.org, airlied@gmail.com, sean@poorly.run
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798172543; l=1582;
 i=shyckless@gmail.com; s=default; h=from:subject:message-id;
 bh=CbBPEtm/qNRKeArhYWagU2Qbn9hjm+lF3ZnOzBLguEI=;
 b=PxrJhblZ988B4dEk69PVHRSrKnewzipG1PBu3NhRpShcxnOB7OMow4AmOSPewoYvDK2RelBOO
 U1nxFqhHzp0CCINT/+JGui/lmW1H3HBdIwSMRDDpmHFQTnBSh9vmavh
X-Developer-Key: i=shyckless@gmail.com; a=ed25519;
 pk=pMtccVGiWES3bV+7YBFuBclkvq2n2HBHQ5azaBrK2lY=
X-Endpoint-Received: by B4 Relay for shyckless@gmail.com/default with auth_id=1498
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Suyuan Wang <stevewong@hust.edu.cn>

msm_gem_object_mmap() sets VM_PFNMAP, and msm_gem_fault() inserts
PFNs with vmf_insert_pfn(). However, the mmap callback does not
reject copy-on-write mappings, which vmf_insert_pfn_prot() does not
support with VM_PFNMAP:

	BUG_ON((vma->vm_flags & VM_PFNMAP) && vma_is_cow_mapping(vma));

So a page fault on a private mapping of a native GEM object can hit
this BUG_ON().

Reject copy-on-write mappings with -EINVAL before setting VM_PFNMAP,
as drm_gem_shmem_mmap() does since commit 39bc27bd6880
("drm/shmem-helper: Fix BUG_ON() on mmap(PROT_WRITE, MAP_PRIVATE)").
Imported dma-bufs are not affected, as they are mapped by the
exporter.

Found with a static analysis tool and checked by hand.

Fixes: 8246913a2e30 ("drm/msm: Switch to pfn mappings")
Cc: stable@vger.kernel.org
Reported-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Suyuan Wang <stevewong@hust.edu.cn>
---
Compile tested only (arm64, W=1). I don't have the hardware, so I have
not run it.
---
 drivers/gpu/drm/msm/msm_gem.c | 3 +++
 1 file changed, 3 insertions(+)

diff --git a/drivers/gpu/drm/msm/msm_gem.c b/drivers/gpu/drm/msm/msm_gem.c
index 6ee0e7d14615..e9af767eb567 100644
--- a/drivers/gpu/drm/msm/msm_gem.c
+++ b/drivers/gpu/drm/msm/msm_gem.c
@@ -1143,6 +1143,9 @@ static int msm_gem_object_mmap(struct drm_gem_object *obj, struct vm_area_struct
 		return ret;
 	}
 
+	if (vma_is_cow_mapping(vma))
+		return -EINVAL;
+
 	vm_flags_set(vma, VM_PFNMAP | VM_DONTEXPAND | VM_DONTDUMP);
 	vma->vm_page_prot = msm_gem_pgprot(msm_obj, vma_get_page_prot(vma));
 




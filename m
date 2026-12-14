From: Dickson Wu <dickson.wu@certik.com>
Date: Mon, 14 Dec 2026 05:44:59 +0000
Subject: [PATCH 6.12.y] drm/xe/oa: Zero OA buffer at allocation
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-xeoa-612-v1-1-11b5fe7b3906@certik.com>
X-B4-Tracking: v=1; b=H4sIAFqCH2sC/zWMQQrCMBBFr1Jm7dQmlCJeRVxMkqmNSCKZKpXSu
 zuxuPv/8XgrCJfIAudmhcLvKDEnPebQgJ8o3Rhj0A+2s4OxpseFM6FOpBNTUBT6zoHqz8JjXH6
 pCwytse0HrjuXl7uzn2unmo6E0RVKfqpIOIU55wdWfvz3Ydu+qoI5kp0AAAA=
X-Change-ID: 20261214-xeoa-612-a8ead121d40b
To: stable@vger.kernel.org
Cc: krishnaiah.bommu@intel.com, tejas.upadhyay@intel.com, 
 rodrigo.vivi@intel.com, intel-xe@lists.freedesktop.org, 
 dri-devel@lists.freedesktop.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797227099; l=3050;
 i=dickson.wu@certik.com; s=dickson-b4; h=from:subject:message-id;
 bh=gKTT4urwPjG1Cz3ysL31Z7pbbxmd9vmD3vM3QQ33IVA=;
 b=Xxki5YkfQapmszNDF0TywKcZXgkPwWQ3FNN/CarBVQyYRu3Zh7WOn7zrnFcFo3AdmizdKKkMN
 AizKQyKQxCdBhm7Ve3s05uc40f/LRErLxRY+9s2xlELD9DM5ZBTypii
X-Developer-Key: i=dickson.wu@certik.com; a=ed25519;
 pk=fxH7FS4FdojeJSGLJzgKdfO51Rvr4EW30yinj2mc1vg=
X-Endpoint-Received: by B4 Relay for dickson.wu@certik.com/dickson-b4 with auth_id=1647
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Bommu Krishnaiah <krishnaiah.bommu@intel.com>

commit fd8662823caa114a63f07222d2aa448f6ac5e864 upstream.

ttm_bo_type_kernel BOs are not guaranteed to be zeroed on allocation and
may contain data from previously freed pages. Since the OA buffer is
mmap'able by userspace, this can expose stale kernel memory contents.

Streams opened with DRM_XE_OA_PROPERTY_OA_DISABLED allocate the OA
buffer without calling xe_oa_init_oa_buffer(). Zero the buffer at
allocation to prevent information disclosure through mmap.

The existing zeroing in xe_oa_init_oa_buffer() remains necessary for
zero report-id/timestamp detection on enable/re-enable.

Fixes: 392bf22238ff ("drm/xe/oa/uapi: OA buffer mmap")
Assisted-by: LLM
Cc: Umesh Nerlige Ramappa <umesh.nerlige.ramappa@intel.com>
Cc: Ghimiray, Himal Prasad <himal.prasad.ghimiray@intel.com>
Signed-off-by: Bommu Krishnaiah <krishnaiah.bommu@intel.com>
Reviewed-by: Himal Prasad Ghimiray <himal.prasad.ghimiray@intel.com>
Reviewed-by: Umesh Nerlige Ramappa <umesh.nerlige.ramappa@intel.com>
Reviewed-by: Tejas Upadhyay <tejas.upadhyay@intel.com>
Link: https://patch.msgid.link/20261006020314.2711762-1-krishnaiah.bommu@intel.com
Signed-off-by: Tejas Upadhyay <tejas.upadhyay@intel.com>
(cherry picked from commit 126c4c5388f9311a390b9b254a835b0cf0f55331)
Signed-off-by: Rodrigo Vivi <rodrigo.vivi@intel.com>
[ adapted to 6.12.y: use bo->size ]
Signed-off-by: Dickson Wu <dickson.wu@certik.com>
---
6.12.y has no xe_bo_size() helper, so the size comes from bo->size,
which holds the allocation size of this fixed, page-aligned buffer.
6.18.y took the fix as 21f41b6daf0d.

Tested on v6.12.121: allmodconfig W=1 build of drivers/gpu/drm/xe/,
base vs patched, no new warnings. x86 QEMU/KVM guests booted with
CONFIG_DRM_XE_KUNIT_TEST=y; 111 xe KUnit cases passed, 0 failed. There
was no Xe GPU, so the OA allocation and mmap path was not exercised.

The backport and the test runs were prepared with AI coding tools
(OpenAI Codex agents, with review by Claude). I went over the result
before signing off.
---
 drivers/gpu/drm/xe/xe_oa.c | 7 +++++++
 1 file changed, 7 insertions(+)

diff --git a/drivers/gpu/drm/xe/xe_oa.c b/drivers/gpu/drm/xe/xe_oa.c
index 58af9556bf2cb..f55cbb52f6dee 100644
--- a/drivers/gpu/drm/xe/xe_oa.c
+++ b/drivers/gpu/drm/xe/xe_oa.c
@@ -869,6 +869,13 @@ static int xe_oa_alloc_oa_buffer(struct xe_oa_stream *stream)
 	if (IS_ERR(bo))
 		return PTR_ERR(bo);
 
+	/*
+	 * ttm_bo_type_kernel BOs are not zeroed on allocation, so the buffer can
+	 * hold stale data from previously freed pages. Since the OA buffer is
+	 * mmap'able by userspace, clear it here to avoid leaking kernel memory.
+	 */
+	xe_map_memset(stream->oa->xe, &bo->vmap, 0, 0, bo->size);
+
 	stream->oa_buffer.bo = bo;
 	/* mmap implementation requires OA buffer to be in system memory */
 	xe_assert(stream->oa->xe, bo->vmap.is_iomem == 0);

---
base-commit: 9d1a0a88d90ae4f45ec1a123b0a20ffd35ae54e4
change-id: 20261214-xeoa-612-a8ead121d40b

Best regards,
--  
Dickson Wu <dickson.wu@certik.com>


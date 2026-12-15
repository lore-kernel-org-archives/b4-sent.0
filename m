From: Zijie Zhao <zzjas98@gmail.com>
Date: Tue, 15 Dec 2026 14:29:41 -0600
Subject: [PATCH] drm/radeon: Bound the IB size of non-VM command
 submissions
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-kbug-l2846-2-v1-1-c5fb026c7e34@gmail.com>
X-B4-Tracking: v=1; b=H4sIADSjIWsC/yXMQQqDMBBA0avIrB1oBo1Dr1JcNHHUqWJLokUQ7
 27U5Vv8v0GUoBLhmW0Q5K9Rv1OCyTPw/XvqBLVJBnqQNWRKHNzS4UhcWCQUJ9xaZuLKQ0p+QVp
 dr92rvh0X9xE/nw/Y9wNzmIszcAAAAA==
X-Change-ID: 20261215-kbug-l2846-2-ebe8f688287c
To: Alex Deucher <alexander.deucher@amd.com>, 
 =?utf-8?q?Christian_K=C3=B6nig?= <christian.koenig@amd.com>
Cc: David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 amd-gfx@lists.freedesktop.org, dri-devel@lists.freedesktop.org, 
 linux-kernel@vger.kernel.org, stable@vger.kernel.org, 
 Zijie Zhao <zzjas98@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797366580; l=1756;
 i=zzjas98@gmail.com; s=20261209; h=from:subject:message-id;
 bh=2GATG+EQfcVNh9uUwYVn6a+Q1XLL5Yz/5rbnBlvNJOU=;
 b=w6rqnSMI25uZpSM4+SDZnhcEhZf8oRP1Y+GcqWnF1iV2ca8Ghewiz3dcsxqXy5/4fNt8YbBAO
 8C0yFOsST8dA5M7LrjV4sVth+FTYxTuRN+uD01j/TkN1qgRXwku2Cdd
X-Developer-Key: i=zzjas98@gmail.com; a=ed25519;
 pk=HjBxYGLAafapgD/ZkFAPuZPQft4Em3KsG+24pbfhdm4=
X-Endpoint-Received: by B4 Relay for zzjas98@gmail.com/20261209 with auth_id=1816
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

radeon_cs_ib_fill() only limits the IB length for VM submissions since
the non-VM check was dropped. Without it, length_dw * 4 can wrap and
radeon_ib_get() returns an IB smaller than length_dw, so the command
stream checker reads and patches memory past its end.

Reject IBs larger than the IB pool. They could never be allocated, so
no valid submission is affected.

Found by a static analysis tool.

Fixes: 28a326c592e3 ("drm/radeon: fixup locking inversion between, mmap_sem and reservations")
Cc: stable@vger.kernel.org
Signed-off-by: Zijie Zhao <zzjas98@gmail.com>
---
The fix and the changelog were drafted with AI assistance (Claude Code,
with a second review by OpenAI Codex), then reviewed by the submitter.

Testing:
- Compile-tested on x86_64 (allmodconfig, W=1):
  drivers/gpu/drm/radeon/radeon_cs.o; no new warnings.
- checkpatch.pl --strict: no errors or warnings.
---
 drivers/gpu/drm/radeon/radeon_cs.c | 4 ++++
 1 file changed, 4 insertions(+)

diff --git a/drivers/gpu/drm/radeon/radeon_cs.c b/drivers/gpu/drm/radeon/radeon_cs.c
index 2b3a2e3377ff..04f88bc7e291 100644
--- a/drivers/gpu/drm/radeon/radeon_cs.c
+++ b/drivers/gpu/drm/radeon/radeon_cs.c
@@ -655,6 +655,10 @@ static int radeon_cs_ib_fill(struct radeon_device *rdev, struct radeon_cs_parser
 		}
 	}
 	ib_chunk = parser->chunk_ib;
+	if (ib_chunk->length_dw > RADEON_IB_POOL_SIZE * 64 * 1024 / 4) {
+		DRM_ERROR("cs IB too big: %u\n", ib_chunk->length_dw);
+		return -EINVAL;
+	}
 
 	r =  radeon_ib_get(rdev, parser->ring, &parser->ib,
 			   vm, ib_chunk->length_dw * 4);

---
base-commit: 9d51c9ed1cd033a1aa7318dee554635ca4a6661e
change-id: 20261215-kbug-l2846-2-ebe8f688287c

Best regards,
--  
Zijie Zhao <zzjas98@gmail.com>


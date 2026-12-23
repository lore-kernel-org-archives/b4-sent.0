From: Weidong Wang <weidongw@illinois.edu>
Date: Tue, 22 Dec 2026 18:56:58 -0600
Subject: [PATCH] vfio: Reject a zero-length DMA logging range
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-kbug-l3195r-v1-1-25ab92812a61@illinois.edu>
X-B4-Tracking: v=1; b=H4sIAFkcK2sC/yXMQQ5AMBBA0as0s9ZERwiuIhbVDgZBWkQi7q5Yv
 sX/F3hyTB5KcYGjgz0vc4CKBJhezx1JtsGAMWYKEeXY7J2cElWkTuaJtinlsc3QQihWRy2f362
 qf/u9Gchs7wLu+wFI4/NmbwAAAA==
X-Change-ID: 20261222-kbug-l3195r-83ad5e80d62d
To: Alex Williamson <alex@shazbot.org>
Cc: Yishai Hadas <yishaih@nvidia.com>, kvm@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Weidong Wang <weidongw@illinois.edu>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797987417; l=1729;
 i=weidongw@illinois.edu; s=20261108; h=from:subject:message-id;
 bh=tN4F8TOck882GB2s75Cf6lrhEbB+yJ8VpipRzsHwpHA=;
 b=/iimB+9ZOpgsmiz+3MweRfDzb+pq0yqmN8mOHCYm9KQz//nTY7We+k7se0WrEsdaDL/sOOoBd
 4qNk5WDuYBOAYWTBqntchTYMi7EU0s8kTtSJB7+I/6p1kmt+0HbC4Cp
X-Developer-Key: i=weidongw@illinois.edu; a=ed25519;
 pk=DR2S1xPEa5sELrWPfOpvUphJQ2VHC+MDc/wJavE/ifg=
X-Endpoint-Received: by B4 Relay for weidongw@illinois.edu/20261108 with auth_id=1449
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

vfio_ioctl_device_feature_logging_start() accepts a range with length
0, since it is aligned and does not overflow. The node is then stored
with last = iova - 1, which is an inverted interval, or [0, ULONG_MAX]
for iova 0, and passed to the driver's log_start(). mlx5 and pds
compute the range length as last - start + 1 and get 0.

Return -EINVAL for such a range. This changes the uAPI: a zero-length
range was accepted before, but it covers no pages to track.

Found by a static analysis tool.

Fixes: 80c4b92a2dc4 ("vfio: Introduce the DMA logging feature support")
Signed-off-by: Weidong Wang <weidongw@illinois.edu>
---
The fix and the changelog were drafted with AI assistance (Claude Code,
with a second review by OpenAI Codex), then reviewed by the submitter.

Testing:
- Compile-tested on x86_64 (allmodconfig, W=1):
  drivers/vfio/vfio_main.o; no new warnings.
- checkpatch.pl --strict: no errors or warnings.
---
 drivers/vfio/vfio_main.c | 3 ++-
 1 file changed, 2 insertions(+), 1 deletion(-)

diff --git a/drivers/vfio/vfio_main.c b/drivers/vfio/vfio_main.c
index 4e5d738ccf4b..4618fc501dd7 100644
--- a/drivers/vfio/vfio_main.c
+++ b/drivers/vfio/vfio_main.c
@@ -1114,7 +1114,8 @@ vfio_ioctl_device_feature_logging_start(struct vfio_device *device,
 			ret = -EFAULT;
 			goto end;
 		}
-		if (!IS_ALIGNED(range.iova, control.page_size) ||
+		if (!range.length ||
+		    !IS_ALIGNED(range.iova, control.page_size) ||
 		    !IS_ALIGNED(range.length, control.page_size)) {
 			ret = -EINVAL;
 			goto end;

---
base-commit: f920bde87fe6c62b993e72e9a1eeb4cff7cf4268
change-id: 20261222-kbug-l3195r-83ad5e80d62d

Best regards,
--  
Weidong Wang <weidongw@illinois.edu>


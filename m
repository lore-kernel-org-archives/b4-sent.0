From: Zijie Zhao <zzjas98@gmail.com>
Date: Thu, 10 Dec 2026 15:39:06 -0600
Subject: [PATCH] rbd: validate striping parameters read from the image
 header
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-kbug-l2494-v1-1-50785e0361ce@gmail.com>
X-B4-Tracking: v=1; b=H4sIAPobG2sC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDI0MD3eyk0nTdHCMTSxNdi0QDQ8MUcyMDSwNTJaCGgqLUtMwKsGHRsRB
 +cWlSVmpyCcgEpdpaAKsrkp1uAAAA
X-Change-ID: 20261210-kbug-l2494-8a011d720905
To: Ilya Dryomov <idryomov@gmail.com>
Cc: Dongsheng Yang <dongsheng.yang@linux.dev>, Jens Axboe <axboe@kernel.dk>, 
 Jason Dillaman <dillaman@redhat.com>, ceph-devel@vger.kernel.org, 
 linux-block@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Zijie Zhao <zzjas98@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796938746; l=1994;
 i=zzjas98@gmail.com; s=20261209; h=from:subject:message-id;
 bh=1JRPikGEyAjkVmohuwut0AHpPfFk5c8gq3lZFm9ItRE=;
 b=YLr2sQoFYXDqgQd8YbyyjKRr7c4IyXvB5rhKrcjmEh2kbRcV0Ib6gebEKS3RIDbFu+ahkHOoo
 buajfnOkABqDzw/vcHBDOPfOTdcgjj82ZI16R20SooDAhRY1KvQ857y
X-Developer-Key: i=zzjas98@gmail.com; a=ed25519;
 pk=HjBxYGLAafapgD/ZkFAPuZPQft4Em3KsG+24pbfhdm4=
X-Endpoint-Received: by B4 Relay for zzjas98@gmail.com/20261209 with auth_id=1816
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

rbd_init_layout() stores the 64-bit stripe_unit and stripe_count from
the image header in the 32-bit ceph_file_layout fields after checking
only for zero. A stripe_count that is a multiple of 2^32 is truncated
to 0, and so is such a stripe_unit; a stripe_unit larger than the
object size gives zero stripes per object. The striper then divides by
zero in ceph_calc_file_object_mapping() or ceph_get_num_objects().

Fail the header read if stripe_count does not fit in 32 bits or
stripe_unit is not a factor of the object size.

Found by a static analysis tool.

Fixes: b13318521776 ("rbd: allow "fancy" striping")
Signed-off-by: Zijie Zhao <zzjas98@gmail.com>
---
The fix and the changelog were drafted with AI assistance (Claude Code,
with a second review by OpenAI Codex), then reviewed by the submitter.

Testing:
- Compile-tested on x86_64 (allmodconfig, W=1): drivers/block/rbd.o; no
  new warnings.
- checkpatch.pl --strict: no errors or warnings.
---
 drivers/block/rbd.c | 10 ++++++++++
 1 file changed, 10 insertions(+)

diff --git a/drivers/block/rbd.c b/drivers/block/rbd.c
index 54892ea50548..ce636108c68e 100644
--- a/drivers/block/rbd.c
+++ b/drivers/block/rbd.c
@@ -6706,6 +6706,16 @@ static int rbd_dev_v2_header_onetime(struct rbd_device *rbd_dev,
 					       &header->stripe_count);
 		if (ret)
 			return ret;
+
+		/* zero means default, see rbd_init_layout() */
+		if (header->stripe_unit && header->stripe_count &&
+		    (header->stripe_unit > rbd_obj_bytes(header) ||
+		     rbd_obj_bytes(header) % (u32)header->stripe_unit ||
+		     header->stripe_count > U32_MAX)) {
+			rbd_warn(rbd_dev, "invalid striping: su %llu sc %llu",
+				 header->stripe_unit, header->stripe_count);
+			return -EINVAL;
+		}
 	}
 
 	if (header->features & RBD_FEATURE_DATA_POOL) {

---
base-commit: a407f99619029b76548774af1006319f810bb345
change-id: 20261210-kbug-l2494-8a011d720905

Best regards,
--  
Zijie Zhao <zzjas98@gmail.com>


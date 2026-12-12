From: Dickson Wu <dickson.wu@certik.com>
Date: Sat, 12 Dec 2026 01:32:56 +0000
Subject: [PATCH 6.1.y] vduse: validate virtqueue alignment
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261212-vduse-61-v1-1-7512e82ca665@certik.com>
X-B4-Tracking: v=1; b=H4sIAEekHGsC/zWMQQrCMBAAv1L27NYmSAx+RTxkk9VGJJFsW5TSv
 5soHmcYZgXhElng1K1QeIkSc6qgdh340aUbYwyVQQ/aKK00LmEWRqNwsEey2lgKdICaPwtf4+u
 7OoPpVf+Gy0/LTHf2U9u0kFwdUHHJj00JpzDl/MDm9/89bNsHuxTeP5wAAAA=
X-Change-ID: 20261212-vduse-61-087b8268bdb4
To: stable@vger.kernel.org
Cc: Jia Jia <physicalmtea@gmail.com>, mst@redhat.com, 
 Jason Wang <jasowang@redhat.com>, virtualization@lists.linux.dev
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797039176; l=2966;
 i=dickson.wu@certik.com; s=dickson-b4; h=from:subject:message-id;
 bh=BBmLPLRae+V+Mf2EyKsjnm+i5jAhj0uvgd+GJpk3GtY=;
 b=wYvsymw3l1k8pkx7HfMdi0dr9W9RmmHrCJyw9+u/jUTPvEXTgv/PUhmwAnPcG7xOpcOFkEr7G
 sO2m6rO67paDPTklDaUQRBVyE+R16gn5jNsiEuGOIfWaBdaLoFpexGj
X-Developer-Key: i=dickson.wu@certik.com; a=ed25519;
 pk=fxH7FS4FdojeJSGLJzgKdfO51Rvr4EW30yinj2mc1vg=
X-Endpoint-Received: by B4 Relay for dickson.wu@certik.com/dickson-b4 with auth_id=1647
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Jia Jia <physicalmtea@gmail.com>

commit fa2c25b4add57888acfa89e398389e267bff3dcf upstream.

vduse_validate_config() only checks the upper bound of vq_align. Invalid
values can therefore reach vring_create_virtqueue_map(). The split-ring
helpers use align - 1 as a bit mask, so the alignment must be a non-zero
power of two. A zero value makes vring_size() drop the descriptor and
available-ring part and vring_init() leave the used ring pointer NULL.

The VIRTIO spec requires the used ring to start at an address
aligned to at least 4 bytes. Reject values below VRING_USED_ALIGN_SIZE as
well as non-power-of-two values before they reach the virtio ring helpers.

Opening a virtio-net device created with vq_align=0 triggered:

BUG: KASAN: null-ptr-deref in virtqueue_kick_prepare_split+0xe3/0x100
Read of size 2 at addr 0000000000000000 by task systemd-network/1062

Call Trace (relevant frames):
 dump_stack_lvl
 print_report
 kasan_report
 __asan_load2
 virtqueue_kick_prepare_split+0xe3/0x100
 virtqueue_kick_prepare+0x40/0x60
 try_fill_recv+0x857/0x1250
 virtnet_open+0x189/0x460
 __dev_open+0x225/0x390
 __dev_change_flags+0x368/0x3b0
 netif_change_flags+0x56/0xc0
 do_setlink.isra.0+0x68c/0x1e30

Validate the value before it reaches the virtio ring helpers.

Fixes: c8a6153b6c59 ("vduse: Introduce VDUSE - vDPA Device in Userspace")
Signed-off-by: Jia Jia <physicalmtea@gmail.com>
Signed-off-by: Michael S. Tsirkin <mst@redhat.com>
Message-ID: <20260830023354.115333-1-physicalmtea@gmail.com>
Signed-off-by: Dickson Wu <dickson.wu@certik.com>
---
6.1.y has the older vduse_validate_config(); the added checks are
upstream's.

Tested on v6.1.194: x86_64 allmodconfig W=1 build of
drivers/vdpa/vdpa_user/vduse_dev.o, base vs patched, no new warnings.
Under QEMU/KVM, VDUSE_CREATE_DEV with vq_align 0, 2 and 6 succeeds on
the base kernel and fails with EINVAL on the patched one; 4 and 4096
work on both, and 8192 is rejected on both.

The backport and the test runs were prepared with AI coding tools
(OpenAI Codex agents, with review by Claude). I went over the result
before signing off.
---
 drivers/vdpa/vdpa_user/vduse_dev.c | 4 +++-
 1 file changed, 3 insertions(+), 1 deletion(-)

diff --git a/drivers/vdpa/vdpa_user/vduse_dev.c b/drivers/vdpa/vdpa_user/vduse_dev.c
index 6f8b3fa69b7f4..565ba59e5f007 100644
--- a/drivers/vdpa/vdpa_user/vduse_dev.c
+++ b/drivers/vdpa/vdpa_user/vduse_dev.c
@@ -1462,7 +1462,9 @@ static bool vduse_validate_config(struct vduse_dev_config *config)
 			 sizeof(config->reserved)))
 		return false;
 
-	if (config->vq_align > PAGE_SIZE)
+	if (config->vq_align < VRING_USED_ALIGN_SIZE ||
+	    !is_power_of_2(config->vq_align) ||
+	    config->vq_align > PAGE_SIZE)
 		return false;
 
 	if (config->config_size > PAGE_SIZE)

---
base-commit: 4560fa720c48d7341a248bbd0d722db71ba6b421
change-id: 20261212-vduse-61-087b8268bdb4

Best regards,
--  
Dickson Wu <dickson.wu@certik.com>


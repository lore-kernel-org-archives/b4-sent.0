From: James Sawyer <james@jamessawyer.co.uk>
Date: Wed, 23 Dec 2026 02:04:33 +0000
Subject: [PATCH RFC] vdpa/mlx5: do not use a fixed Toeplitz key for the RX
 TIR
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261223-b4-vdpa-rss-key-v1-1-e4d3bc1a36ed@jamessawyer.co.uk>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDIyNj3SQT3bKUgkTdouJi3ezUSt0USwvjJDMjA0sj00QloK6CotS0zAq
 widFKQW7OSrEQweLSpKzU5BKQWUq1tQBVxwUKeAAAAA==
X-Change-ID: 20261223-b4-vdpa-rss-key-d983b620925a
To: Dragos Tatulea <dtatulea@nvidia.com>, 
 "Michael S. Tsirkin" <mst@redhat.com>, Jason Wang <jasowangio@gmail.com>, 
 =?utf-8?q?Eugenio_P=C3=A9rez?= <eperezma@redhat.com>, 
 Xuan Zhuo <xuanzhuo@linux.alibaba.com>
Cc: virtualization@lists.linux.dev, James Sawyer <james@jamessawyer.co.uk>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797991473; l=3236;
 i=james@jamessawyer.co.uk; s=20261203; h=from:subject:message-id;
 bh=pPEA00yp3lNoXGB9B6OkMHdYNA6g5wQLZkcUMGg+fQs=;
 b=1/4D0WqjtcMFedyQq3AO0Wn+GCiHaygZx5wgeDgjOu7JUnrzz2nlSN6W0WVEU1FQD7AVnkUOM
 gqo0IUC5UTlCBQbgaLicEe4k1uwSdMAPgZDAuNFbAkBsBzF4oBpqqNY
X-Developer-Key: i=james@jamessawyer.co.uk; a=ed25519;
 pk=97d0xHacZOmlJXs5Pj8Vv8mVWW2CBNhqBLMVT3VQjis=
X-Endpoint-Received: by B4 Relay for james@jamessawyer.co.uk/20261203 with auth_id=1733
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

create_tir() programs a fixed, built-in Toeplitz key, so which receive
virtqueue a guest flow lands on depends only on its 4-tuple, and anyone
with the driver source can compute it. A remote sender can therefore
pick flows that share a chosen flow's virtqueue (and vCPU), defeating
the spreading the TIR exists to provide.

Use netdev_rss_key_fill(), as commit 960fb622f851 ("net: provide a per
host RSS key generic infrastructure") recommends for drivers. That also
picks up the fixup that makes the key spread consecutive port values
over every power-of-two queue count.

RFC: this hands the host-wide key to a device whose queue placement the
guest can observe. Toeplitz is linear in the key, so a guest that
records the virtqueue each of its own flows arrives on can, in
principle, solve for the key bits covered by the 4-tuple. The host key
is already world-readable on the host via
/proc/sys/net/core/netdev_rss_key, so it is not treated as a secret
there. If guests should not learn it, the alternative is a per-device
get_random_bytes() key. That loses the queue-spreading fixup, which is
static to net/ethtool/common.c. Which do the maintainers prefer?

Signed-off-by: James Sawyer <james@jamessawyer.co.uk>
---
Single-patch RFC; see the patch description.
---
 drivers/vdpa/mlx5/net/mlx5_vnet.c | 8 ++------
 1 file changed, 2 insertions(+), 6 deletions(-)

diff --git a/drivers/vdpa/mlx5/net/mlx5_vnet.c b/drivers/vdpa/mlx5/net/mlx5_vnet.c
index a175f734517d..301efa8696a3 100644
--- a/drivers/vdpa/mlx5/net/mlx5_vnet.c
+++ b/drivers/vdpa/mlx5/net/mlx5_vnet.c
@@ -2,6 +2,7 @@
 /* Copyright (c) 2020 Mellanox Technologies Ltd. */
 
 #include <linux/module.h>
+#include <linux/netdevice.h>
 #include <linux/vdpa.h>
 #include <linux/vringh.h>
 #include <uapi/linux/virtio_net.h>
@@ -1822,11 +1823,6 @@ static int create_tir(struct mlx5_vdpa_net *ndev)
 #define HASH_IP_L4PORTS                                                                            \
 	(MLX5_HASH_FIELD_SEL_SRC_IP | MLX5_HASH_FIELD_SEL_DST_IP | MLX5_HASH_FIELD_SEL_L4_SPORT |  \
 	 MLX5_HASH_FIELD_SEL_L4_DPORT)
-	static const u8 rx_hash_toeplitz_key[] = { 0x2c, 0xc6, 0x81, 0xd1, 0x5b, 0xdb, 0xf4, 0xf7,
-						   0xfc, 0xa2, 0x83, 0x19, 0xdb, 0x1a, 0x3e, 0x94,
-						   0x6b, 0x9e, 0x38, 0xd9, 0x2c, 0x9c, 0x03, 0xd1,
-						   0xad, 0x99, 0x44, 0xa7, 0xd9, 0x56, 0x3d, 0x59,
-						   0x06, 0x3c, 0x25, 0xf3, 0xfc, 0x1f, 0xdc, 0x2a };
 	void *rss_key;
 	void *outer;
 	void *tirc;
@@ -1844,7 +1840,7 @@ static int create_tir(struct mlx5_vdpa_net *ndev)
 	MLX5_SET(tirc, tirc, rx_hash_symmetric, 1);
 	MLX5_SET(tirc, tirc, rx_hash_fn, MLX5_RX_HASH_FN_TOEPLITZ);
 	rss_key = MLX5_ADDR_OF(tirc, tirc, rx_hash_toeplitz_key);
-	memcpy(rss_key, rx_hash_toeplitz_key, sizeof(rx_hash_toeplitz_key));
+	netdev_rss_key_fill(rss_key, MLX5_FLD_SZ_BYTES(tirc, rx_hash_toeplitz_key));
 
 	outer = MLX5_ADDR_OF(tirc, tirc, rx_hash_field_selector_outer);
 	MLX5_SET(rx_hash_field_select, outer, l3_prot_type, MLX5_L3_PROT_TYPE_IPV4);

---
base-commit: 52ea7895c537e60cb3b6e15831ab729d3f9fac2e
change-id: 20261223-b4-vdpa-rss-key-d983b620925a

Best regards,
--  
James Sawyer <james@jamessawyer.co.uk>


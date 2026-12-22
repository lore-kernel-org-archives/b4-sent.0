From: =?utf-8?q?Eren_=C3=96zen?= <erenozen@protonmail.com>
Date: Tue, 22 Dec 2026 21:48:51 +0300
Subject: [PATCH 2/4] drm/dp_mst: Reject 10-bit and out-of-range I2C
 addresses
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261222-dp-i2c-10bit-v1-2-f08a46b7f6ee@protonmail.com>
References: <20261222-dp-i2c-10bit-v1-0-f08a46b7f6ee@protonmail.com>
In-Reply-To: <20261222-dp-i2c-10bit-v1-0-f08a46b7f6ee@protonmail.com>
To: Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Jani Nikula <jani.nikula@intel.com>, Thierry Reding <treding@nvidia.com>, 
 Alex Deucher <alexander.deucher@amd.com>
Cc: Tom Chung <chiahsuan.chung@amd.com>, dri-devel@lists.freedesktop.org, 
 linux-i2c@vger.kernel.org, linux-kernel@vger.kernel.org, 
 =?utf-8?q?Eren_=C3=96zen?= <erenozen@protonmail.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797965332; l=1781;
 i=erenozen@protonmail.com; s=20261110; h=from:subject:message-id;
 bh=Qo/nvS5UYTZl2JJWeQPCDpKXjdMk3F+kJIMmgep01r4=;
 b=rI3Mz/rHTCglne/fOTibkmuQiD0Eu2ryN5IAIOjfiZLy3snZJ0mtdiypiE6+kfZ+7z6868nKO
 K1GUf2iCqVJC8/V08ez/SYMnDEwroGXmodhGSzMNeZBkbw8LzQZJckh
X-Developer-Key: i=erenozen@protonmail.com; a=ed25519;
 pk=tPAwfVmIbYF3QziJ3LcoTIZDU12BsjVK+EkAB9nN1gA=
X-Endpoint-Received: by B4 Relay for erenozen@protonmail.com/20261110 with auth_id=1479
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

drm_dp_mst_i2c_functionality() reports I2C_FUNC_10BIT_ADDR, but
drm_dp_mst_i2c_xfer() ignores I2C_M_TEN and the sideband message
encoder keeps only the low 7 bits of the address. A 10-bit access to
0x050 and an access to 0x150 both end up at 0x50 on the remote I2C bus.

Stop reporting I2C_FUNC_10BIT_ADDR and fail the transfer with -EINVAL
before anything is sent if a message has I2C_M_TEN set or an address
above 0x7f.

Fixes: ad7f8a1f9ced ("drm/helper: add Displayport multi-stream helper (v0.6)")
Signed-off-by: Eren Özen <erenozen@protonmail.com>
---
 drivers/gpu/drm/display/drm_dp_mst_topology.c | 10 +++++++---
 1 file changed, 7 insertions(+), 3 deletions(-)

diff --git a/drivers/gpu/drm/display/drm_dp_mst_topology.c b/drivers/gpu/drm/display/drm_dp_mst_topology.c
index 7ce9e212770a..9f5bfbf749a7 100644
--- a/drivers/gpu/drm/display/drm_dp_mst_topology.c
+++ b/drivers/gpu/drm/display/drm_dp_mst_topology.c
@@ -5941,7 +5941,12 @@ static int drm_dp_mst_i2c_xfer(struct i2c_adapter *adapter,
 		container_of(aux, struct drm_dp_mst_port, aux);
 	struct drm_dp_mst_branch *mstb;
 	struct drm_dp_mst_topology_mgr *mgr = port->mgr;
-	int ret;
+	int i, ret;
+
+	for (i = 0; i < num; i++) {
+		if ((msgs[i].flags & I2C_M_TEN) || msgs[i].addr > 0x7f)
+			return -EINVAL;
+	}
 
 	mstb = drm_dp_mst_topology_get_mstb_validated(mgr, port->parent);
 	if (!mstb)
@@ -5964,8 +5969,7 @@ static u32 drm_dp_mst_i2c_functionality(struct i2c_adapter *adapter)
 {
 	return I2C_FUNC_I2C | I2C_FUNC_SMBUS_EMUL |
 	       I2C_FUNC_SMBUS_READ_BLOCK_DATA |
-	       I2C_FUNC_SMBUS_BLOCK_PROC_CALL |
-	       I2C_FUNC_10BIT_ADDR;
+	       I2C_FUNC_SMBUS_BLOCK_PROC_CALL;
 }
 
 static const struct i2c_algorithm drm_dp_mst_i2c_algo = {

-- 
2.56.1


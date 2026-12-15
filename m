From: Zijie Zhao <zzjas98@gmail.com>
Date: Tue, 15 Dec 2026 15:22:05 -0600
Subject: [PATCH] platform/mellanox: nvsw-sn2201: Fix double put of static
 device adapters
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-kbug-l2887-v1-1-d3f43dfeec57@gmail.com>
X-B4-Tracking: v=1; b=H4sIAHyvIWsC/yXMTQ5AMBBA4avIrDXR1v9VxKLVwSBIi0jE3RXLb
 /HeBQ4toYMyuMDiQY6W2YOHATS9mjtkZLxBRCLlgids1HvHJpHnGZOZkgUqHStjwAerxZbOb1b
 Vv92uB2y29wD3/QAOVJhrbgAAAA==
X-Change-ID: 20261215-kbug-l2887-37a39eab4add
To: Hans de Goede <hansg@kernel.org>, 
 =?utf-8?q?Ilpo_J=C3=A4rvinen?= <ilpo.jarvinen@linux.intel.com>, 
 Vadim Pasternak <vadimp@nvidia.com>
Cc: Michael Shych <michaelsh@nvidia.com>, 
 platform-driver-x86@vger.kernel.org, Zijie Zhao <zzjas98@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797369724; l=3484;
 i=zzjas98@gmail.com; s=20261209; h=from:subject:message-id;
 bh=wWivU/YSwQXuFqf+E3CdXzXkhUSuMousstezGuS1uF8=;
 b=EmYGs5qk8WzNaSuN2yCmyXHgr9SPAVFsD26RysnGqQofgpW5CPL165sk0n2q0LPlMab+kw6LD
 eyJ4ERQObEhBsqf1kPkPSl7P7RAJAKQzHWjndrolmLfL5YOjY4VEE9R
X-Developer-Key: i=zzjas98@gmail.com; a=ed25519;
 pk=HjBxYGLAafapgD/ZkFAPuZPQft4Em3KsG+24pbfhdm4=
X-Endpoint-Received: by B4 Relay for zzjas98@gmail.com/20261209 with auth_id=1816
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

nvsw_sn2201_config_post_init() drops the adapter reference of each
static device right after looking it up, but keeps the pointer, so
nvsw_sn2201_destroy_static_devices() puts the adapter again on board
removal. The static clients drop references they do not own, which can
warn or hang during adapter teardown.

Put the adapter in nvsw_sn2201_destroy_static_devices() only for the
main mux, whose reference is held.

Found by a static analysis tool.

Fixes: 662f24826f95 ("platform/mellanox: Add support for new SN2201 system")
Signed-off-by: Zijie Zhao <zzjas98@gmail.com>
---
The fix and the changelog were drafted with AI assistance (Claude Code,
with a second review by OpenAI Codex), then reviewed by the submitter.

Testing:
- Compile-tested on x86_64 (allmodconfig, W=1):
  drivers/platform/mellanox/nvsw-sn2201.o; no new warnings.
- checkpatch.pl --strict: no errors or warnings.
---
 drivers/platform/mellanox/nvsw-sn2201.c | 14 ++++++++------
 1 file changed, 8 insertions(+), 6 deletions(-)

diff --git a/drivers/platform/mellanox/nvsw-sn2201.c b/drivers/platform/mellanox/nvsw-sn2201.c
index d4d1970c47e4..f5f2bd8711e1 100644
--- a/drivers/platform/mellanox/nvsw-sn2201.c
+++ b/drivers/platform/mellanox/nvsw-sn2201.c
@@ -1013,7 +1013,8 @@ nvsw_sn2201_create_static_devices(struct nvsw_sn2201 *nvsw_sn2201,
 }
 
 static void nvsw_sn2201_destroy_static_devices(struct nvsw_sn2201 *nvsw_sn2201,
-					       struct mlxreg_hotplug_device *devs, int size)
+					       struct mlxreg_hotplug_device *devs, int size,
+					       bool put_adapter)
 {
 	struct mlxreg_hotplug_device *dev = devs;
 	int i;
@@ -1023,7 +1024,8 @@ static void nvsw_sn2201_destroy_static_devices(struct nvsw_sn2201 *nvsw_sn2201,
 		if (dev->client) {
 			i2c_unregister_device(dev->client);
 			dev->client = NULL;
-			i2c_put_adapter(dev->adapter);
+			if (put_adapter)
+				i2c_put_adapter(dev->adapter);
 			dev->adapter = NULL;
 		}
 	}
@@ -1258,10 +1260,10 @@ static int nvsw_sn2201_i2c_completion_notify(void *handle, int id)
 i2c_get_adapter_fail:
 	/* Destroy SN2201 static I2C devices. */
 	nvsw_sn2201_destroy_static_devices(nvsw_sn2201, nvsw_sn2201->sn2201_devs,
-					   nvsw_sn2201->sn2201_devs_num);
+					   nvsw_sn2201->sn2201_devs_num, false);
 	/* Destroy main mux device. */
 	nvsw_sn2201_destroy_static_devices(nvsw_sn2201, nvsw_sn2201->main_mux_devs,
-					   nvsw_sn2201->main_mux_devs_num);
+					   nvsw_sn2201->main_mux_devs_num, true);
 nvsw_sn2201_create_static_devices_fail:
 	i2c_put_adapter(nvsw_sn2201->main_mux_devs->adapter);
 i2c_get_adapter_main_fail:
@@ -1333,14 +1335,14 @@ static void nvsw_sn2201_remove(struct platform_device *pdev)
 	/* Destroy SN2201 static I2C devices. */
 	nvsw_sn2201_destroy_static_devices(nvsw_sn2201,
 					   nvsw_sn2201->sn2201_devs,
-					   nvsw_sn2201->sn2201_devs_num);
+					   nvsw_sn2201->sn2201_devs_num, false);
 
 	i2c_put_adapter(nvsw_sn2201->cpld_devs->adapter);
 	nvsw_sn2201->cpld_devs->adapter = NULL;
 	/* Destroy main mux device. */
 	nvsw_sn2201_destroy_static_devices(nvsw_sn2201,
 					   nvsw_sn2201->main_mux_devs,
-					   nvsw_sn2201->main_mux_devs_num);
+					   nvsw_sn2201->main_mux_devs_num, true);
 
 	/* Unregister I2C controller. */
 	if (nvsw_sn2201->pdev_i2c)

---
base-commit: 741be8d29b7ed4f9410ff8e70589e93b816f150a
change-id: 20261215-kbug-l2887-37a39eab4add

Best regards,
--  
Zijie Zhao <zzjas98@gmail.com>


From: Suyuan Wang <shyckless@gmail.com>
Date: Mon, 07 Dec 2026 15:46:53 +0000
Subject: [PATCH] i2c: sh_mobile: Disable runtime PM on probe failure
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261207-sh-mobile-i2c-v1-1-3095369181f3@gmail.com>
X-B4-Tracking: v=1; b=H4sIAOzUFmsC/yXMyw5AMBCF4VeRWWvSVqJ4FbHQGoy4pYNIxLsrl
 l9Ozn8BoydkKKILPB7EtMwBKo7A9fXcoaAmGLTUqdLSCO7FtFgaw6CdUCZPGpNJxNxA+KweWzq
 /Xln95t0O6LY3Avf9AE1RQ/RxAAAA
X-Change-ID: 20261207-sh-mobile-i2c-1793d780ee97
To: wsa+renesas@sang-engineering.com, andi.shyti@kernel.org
Cc: linux-i2c@vger.kernel.org, linux-renesas-soc@vger.kernel.org, 
 linux-kernel@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796658412; l=1609;
 i=shyckless@gmail.com; s=default; h=from:subject:message-id;
 bh=MM4L9/0TkmYf/Fy6a9LuhRbwyMxV6S/qwjsVgKzCrzQ=;
 b=8lOv4K+ClsBq1/97b0QKyOoME59BgJsJYOlPBadUM2Hi5J5qjdX6e9JC7HgwEuL1h5OT7GGm5
 Y6Bu+mMxdNdB7U8wdITwYbFNjAMxw83ZBzPRzieFt26Md+u45CTrLMY
X-Developer-Key: i=shyckless@gmail.com; a=ed25519;
 pk=pMtccVGiWES3bV+7YBFuBclkvq2n2HBHQ5azaBrK2lY=
X-Endpoint-Received: by B4 Relay for shyckless@gmail.com/default with auth_id=1498
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Suyuan Wang <stevewong@hust.edu.cn>

sh_mobile_i2c_probe() calls pm_runtime_enable() before the hardware
setup and before i2c_add_numbered_adapter(). Both can fail, for example
the setup returns -EINVAL when the timing can't be met. These error paths
return without pm_runtime_disable(). This leaves runtime PM enabled
after the failed probe. If the device is probed again,
pm_runtime_enable() warns that it is unbalanced.

Call pm_runtime_disable() on both error paths, as remove() does.

Found with a static analysis tool and checked by hand.

Fixes: f1a3b994f9df ("i2c: Runtime PM for SuperH Mobile I2C")
Co-developed-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Suyuan Wang <stevewong@hust.edu.cn>
---
Compile tested on arm64 (W=1). I don't have the hardware.
---
 drivers/i2c/busses/i2c-sh_mobile.c | 5 ++++-
 1 file changed, 4 insertions(+), 1 deletion(-)

diff --git a/drivers/i2c/busses/i2c-sh_mobile.c b/drivers/i2c/busses/i2c-sh_mobile.c
index 1aefa1bb54ce..c34c969c2fee 100644
--- a/drivers/i2c/busses/i2c-sh_mobile.c
+++ b/drivers/i2c/busses/i2c-sh_mobile.c
@@ -911,8 +911,10 @@ static int sh_mobile_i2c_probe(struct platform_device *dev)
 	}
 
 	pm_runtime_put_sync(&dev->dev);
-	if (ret)
+	if (ret) {
+		pm_runtime_disable(&dev->dev);
 		return ret;
+	}
 
 	/* Init DMA */
 	sg_init_table(&pd->sg, 1);
@@ -939,6 +941,7 @@ static int sh_mobile_i2c_probe(struct platform_device *dev)
 	ret = i2c_add_numbered_adapter(adap);
 	if (ret < 0) {
 		sh_mobile_i2c_release_dma(pd);
+		pm_runtime_disable(&dev->dev);
 		return ret;
 	}
 




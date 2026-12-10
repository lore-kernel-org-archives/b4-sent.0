From: Suyuan Wang <shyckless@gmail.com>
Date: Thu, 10 Dec 2026 14:58:28 +0000
Subject: [PATCH 2/2] media: i2c: alvium: Free the endpoint on probe errors
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-alvium-ep-v1-2-62c4dfbc2289@gmail.com>
References: <20261210-alvium-ep-v1-0-62c4dfbc2289@gmail.com>
In-Reply-To: <20261210-alvium-ep-v1-0-62c4dfbc2289@gmail.com>
To: tomm.merciai@gmail.com, mchehab@kernel.org, mhecht73@gmail.com
Cc: hverkuil@kernel.org, linux-kernel@vger.kernel.org, 
 sakari.ailus@linux.intel.com, linux-media@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796914707; l=1984;
 i=shyckless@gmail.com; s=default; h=from:subject:message-id;
 bh=G+yVjeJWcJw/6mpdQsfzTqeZO2UaZ1VKsyIPyQBGyfU=;
 b=YWb+KZ/pL8N0WbDfZF42QyXvgAfM2MRA9c/CskHZnmszPlfv2Ljq3dgXD1sSk9FB1rYze79sQ
 3YTTaRv+MyzBIUN0j3eJHWq+HRLUo0o6gnDRTe70RFBUBK8CctZj292
X-Developer-Key: i=shyckless@gmail.com; a=ed25519;
 pk=pMtccVGiWES3bV+7YBFuBclkvq2n2HBHQ5azaBrK2lY=
X-Endpoint-Received: by B4 Relay for shyckless@gmail.com/default with auth_id=1498
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Suyuan Wang <stevewong@hust.edu.cn>

alvium_get_dt_data() parses the endpoint with
v4l2_fwnode_endpoint_alloc_parse(), which allocates
alvium->ep.link_frequencies. alvium_probe() only frees it through
alvium_subdev_cleanup() on the err_subdev path. All earlier errors
return without freeing it: a missing or not yet ready vcc-ext-in
regulator, a failed power up or detection, and the err_pm path.

With -EPROBE_DEFER from the regulator this leaks on every probe retry.

Free the endpoint at the end of the error path. The err_subdev path
then calls v4l2_fwnode_endpoint_free() twice, which is fine, because it
sets link_frequencies to NULL.

Found with a static analysis tool and checked by hand.

Fixes: 0a7af872915e ("media: i2c: Add support for alvium camera")
Co-developed-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Suyuan Wang <stevewong@hust.edu.cn>
---
 drivers/media/i2c/alvium-csi2.c | 10 +++++++---
 1 file changed, 7 insertions(+), 3 deletions(-)

diff --git a/drivers/media/i2c/alvium-csi2.c b/drivers/media/i2c/alvium-csi2.c
index fa6fa342130b..14a935ad89cb 100644
--- a/drivers/media/i2c/alvium-csi2.c
+++ b/drivers/media/i2c/alvium-csi2.c
@@ -2445,9 +2445,11 @@ static int alvium_probe(struct i2c_client *client)
 		return ret;
 
 	alvium->reg_vcc = devm_regulator_get_optional(dev, "vcc-ext-in");
-	if (IS_ERR(alvium->reg_vcc))
-		return dev_err_probe(dev, PTR_ERR(alvium->reg_vcc),
-				     "no vcc-ext-in regulator provided\n");
+	if (IS_ERR(alvium->reg_vcc)) {
+		ret = dev_err_probe(dev, PTR_ERR(alvium->reg_vcc),
+				    "no vcc-ext-in regulator provided\n");
+		goto err_free_ep;
+	}
 
 	ret = alvium_set_power(alvium, true);
 	if (ret)
@@ -2510,6 +2512,8 @@ static int alvium_probe(struct i2c_client *client)
 	kfree(alvium->alvium_csi2_fmt);
 err_powerdown:
 	alvium_set_power(alvium, false);
+err_free_ep:
+	v4l2_fwnode_endpoint_free(&alvium->ep);
 
 	return ret;
 }

-- 
2.34.1


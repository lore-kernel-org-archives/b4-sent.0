From: Suyuan Wang <shyckless@gmail.com>
Date: Fri, 11 Dec 2026 14:13:35 +0000
Subject: [PATCH 2/5] media: m88ds3103: Unregister the I2C client if attach
 fails
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261211-dvb-attach-v1-2-56d466a96351@gmail.com>
References: <20261211-dvb-attach-v1-0-56d466a96351@gmail.com>
In-Reply-To: <20261211-dvb-attach-v1-0-56d466a96351@gmail.com>
To: mchehab@kernel.org, hverkuil+cisco@kernel.org
Cc: crope@iki.fi, linux-media@vger.kernel.org, linux-kernel@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796998414; l=1741;
 i=shyckless@gmail.com; s=default; h=from:subject:message-id;
 bh=nezN8eJdomJXnML406NXTvnOdiHMGpKmCHNJQLf+MVM=;
 b=p4PpJHr0Wp7/T5+TyLoalwpDSpsjA6TWgSwI0ylJnH4X6VM8Lg1q42/+Ryh3IfqIUIz1n9n3H
 eX9Ivb71qdaBcvAR/pVNuqeoxsJdT/xDJ7Q+3oknmzvm6wvg30zO7CH
X-Developer-Key: i=shyckless@gmail.com; a=ed25519;
 pk=pMtccVGiWES3bV+7YBFuBclkvq2n2HBHQ5azaBrK2lY=
X-Endpoint-Received: by B4 Relay for shyckless@gmail.com/default with auth_id=1498
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Suyuan Wang <stevewong@hust.edu.cn>

m88ds3103_attach() creates an I2C client with i2c_new_client_device()
and expects m88ds3103_probe() to bind to it. If the probe fails, for
example because the chip ID read fails, i2c_client_has_driver() is false
and the function returns NULL. The client device remains registered
after attach fails, but the normal release path is not reached, because
m88ds3103_release() is only called through a frontend that was never
returned. The client stays until the I2C adapter is removed.

Unregister the client before returning NULL. i2c_unregister_device()
handles an error pointer, so this also covers a failed
i2c_new_client_device().

Found with a static analysis tool and checked by hand.

Fixes: f01919e8f54f ("[media] m88ds3103: add I2C client binding")
Co-developed-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Suyuan Wang <stevewong@hust.edu.cn>
---
 drivers/media/dvb-frontends/m88ds3103.c | 4 +++-
 1 file changed, 3 insertions(+), 1 deletion(-)

diff --git a/drivers/media/dvb-frontends/m88ds3103.c b/drivers/media/dvb-frontends/m88ds3103.c
index d79b88848a8c..db930c71ba0a 100644
--- a/drivers/media/dvb-frontends/m88ds3103.c
+++ b/drivers/media/dvb-frontends/m88ds3103.c
@@ -1967,8 +1967,10 @@ struct dvb_frontend *m88ds3103_attach(const struct m88ds3103_config *cfg,
 	board_info.addr = cfg->i2c_addr;
 	board_info.platform_data = &pdata;
 	client = i2c_new_client_device(i2c, &board_info);
-	if (!i2c_client_has_driver(client))
+	if (!i2c_client_has_driver(client)) {
+		i2c_unregister_device(client);
 		return NULL;
+	}
 
 	*tuner_i2c_adapter = pdata.get_i2c_adapter(client);
 	return pdata.get_dvb_frontend(client);

-- 
2.34.1


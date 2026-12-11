From: Suyuan Wang <shyckless@gmail.com>
Date: Fri, 11 Dec 2026 14:13:37 +0000
Subject: [PATCH 4/5] media: ts2020: Unregister the I2C client if attach
 fails
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261211-dvb-attach-v1-4-56d466a96351@gmail.com>
References: <20261211-dvb-attach-v1-0-56d466a96351@gmail.com>
In-Reply-To: <20261211-dvb-attach-v1-0-56d466a96351@gmail.com>
To: mchehab@kernel.org, hverkuil+cisco@kernel.org
Cc: crope@iki.fi, linux-media@vger.kernel.org, linux-kernel@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796998414; l=1686;
 i=shyckless@gmail.com; s=default; h=from:subject:message-id;
 bh=y48+8PTIWW3b5rj4HwMY0Bsn5msx6xFlbinT6TNuXww=;
 b=L5Luvv/kTSyeDssMzk+fPLeqbNhk9lnaIjKWsANtJOM7vG4ckii/gyGaUDFeSp8qththJvxHZ
 HlyF7O7p3kmDyTryfFfsSONDwCmeM2MWREiymnuiQLCn4EJQr6MwY7k
X-Developer-Key: i=shyckless@gmail.com; a=ed25519;
 pk=pMtccVGiWES3bV+7YBFuBclkvq2n2HBHQ5azaBrK2lY=
X-Endpoint-Received: by B4 Relay for shyckless@gmail.com/default with auth_id=1498
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Suyuan Wang <stevewong@hust.edu.cn>

ts2020_attach() creates an I2C client with i2c_new_client_device() and
expects ts2020_probe() to bind to it. If the probe fails, for example
because the tuner does not answer the register reads,
i2c_client_has_driver() is false and the function returns NULL. The
client device remains registered after attach fails, but the normal
release path is not reached, because ts2020_release() is only installed
as the tuner release callback when the probe succeeds. The client stays
until the I2C adapter is removed.

Unregister the client before returning NULL. i2c_unregister_device()
handles an error pointer, so this also covers a failed
i2c_new_client_device().

Found with a static analysis tool and checked by hand.

Fixes: e6ad9ce3e96b ("[media] ts2020: register I2C driver from legacy media attach")
Co-developed-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Suyuan Wang <stevewong@hust.edu.cn>
---
 drivers/media/dvb-frontends/ts2020.c | 4 +++-
 1 file changed, 3 insertions(+), 1 deletion(-)

diff --git a/drivers/media/dvb-frontends/ts2020.c b/drivers/media/dvb-frontends/ts2020.c
index 8775083f4dd6..4ca36cb3e9ec 100644
--- a/drivers/media/dvb-frontends/ts2020.c
+++ b/drivers/media/dvb-frontends/ts2020.c
@@ -520,8 +520,10 @@ struct dvb_frontend *ts2020_attach(struct dvb_frontend *fe,
 	board_info.addr = config->tuner_address;
 	board_info.platform_data = &pdata;
 	client = i2c_new_client_device(i2c, &board_info);
-	if (!i2c_client_has_driver(client))
+	if (!i2c_client_has_driver(client)) {
+		i2c_unregister_device(client);
 		return NULL;
+	}
 
 	return fe;
 }

-- 
2.34.1


From: Suyuan Wang <shyckless@gmail.com>
Date: Fri, 11 Dec 2026 14:13:38 +0000
Subject: [PATCH 5/5] media: cxd2820r: Unregister the I2C client if attach
 fails
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261211-dvb-attach-v1-5-56d466a96351@gmail.com>
References: <20261211-dvb-attach-v1-0-56d466a96351@gmail.com>
In-Reply-To: <20261211-dvb-attach-v1-0-56d466a96351@gmail.com>
To: mchehab@kernel.org, hverkuil+cisco@kernel.org
Cc: crope@iki.fi, linux-media@vger.kernel.org, linux-kernel@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796998414; l=1735;
 i=shyckless@gmail.com; s=default; h=from:subject:message-id;
 bh=7qucWyNW4vqiCmg23FvGgKYVLFCGnpk43PI1s8/c8EE=;
 b=PDGXjBrwKeSxMBMXDPMOCoWsF6WZAAjHdFKk1+kFTWuWLlx2TQKa7rjn7l82jJ05lftITQLXS
 y9OyIYq6zl5CcM4a26iKg4CYbNlphNcPLVnBMw57u9pF3+tEuRgZ7Rm
X-Developer-Key: i=shyckless@gmail.com; a=ed25519;
 pk=pMtccVGiWES3bV+7YBFuBclkvq2n2HBHQ5azaBrK2lY=
X-Endpoint-Received: by B4 Relay for shyckless@gmail.com/default with auth_id=1498
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Suyuan Wang <stevewong@hust.edu.cn>

cxd2820r_attach() creates an I2C client with i2c_new_client_device() and
expects cxd2820r_probe() to bind to it. If the probe fails, for example
because the chip ID read fails or does not match,
i2c_client_has_driver() is false and the function returns NULL. The
client device remains registered after attach fails, but the normal
release path is not reached, because cxd2820r_release() is only called
through a frontend that was never returned. The client stays until the
I2C adapter is removed.

Unregister the client before returning NULL. i2c_unregister_device()
handles an error pointer, so this also covers a failed
i2c_new_client_device().

Found with a static analysis tool and checked by hand.

Fixes: 07fdf7d9f19f ("[media] cxd2820r: add I2C driver bindings")
Co-developed-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Suyuan Wang <stevewong@hust.edu.cn>
---
 drivers/media/dvb-frontends/cxd2820r_core.c | 4 +++-
 1 file changed, 3 insertions(+), 1 deletion(-)

diff --git a/drivers/media/dvb-frontends/cxd2820r_core.c b/drivers/media/dvb-frontends/cxd2820r_core.c
index fbbffe9e7251..b5029a78d28e 100644
--- a/drivers/media/dvb-frontends/cxd2820r_core.c
+++ b/drivers/media/dvb-frontends/cxd2820r_core.c
@@ -531,8 +531,10 @@ struct dvb_frontend *cxd2820r_attach(const struct cxd2820r_config *config,
 	board_info.addr = config->i2c_address;
 	board_info.platform_data = &pdata;
 	client = i2c_new_client_device(adapter, &board_info);
-	if (!i2c_client_has_driver(client))
+	if (!i2c_client_has_driver(client)) {
+		i2c_unregister_device(client);
 		return NULL;
+	}
 
 	return pdata.get_dvb_frontend(client);
 }

-- 
2.34.1


From: Suyuan Wang <shyckless@gmail.com>
Date: Fri, 11 Dec 2026 14:13:36 +0000
Subject: [PATCH 3/5] media: lgdt330x: Unregister the I2C client if attach
 fails
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261211-dvb-attach-v1-3-56d466a96351@gmail.com>
References: <20261211-dvb-attach-v1-0-56d466a96351@gmail.com>
In-Reply-To: <20261211-dvb-attach-v1-0-56d466a96351@gmail.com>
To: mchehab@kernel.org, hverkuil+cisco@kernel.org
Cc: crope@iki.fi, linux-media@vger.kernel.org, linux-kernel@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796998414; l=1727;
 i=shyckless@gmail.com; s=default; h=from:subject:message-id;
 bh=ttrfda2vmmKF1PG8dxtKijrfBaDxFt9MH9XeY0bgnxE=;
 b=ACFZ8ltC+7BWdXbw4NXZRX/Q5YgCb6im+jQbKrFu2ZGkm5S6HkQ4Z3FLUDl2p8OiumNAYOY9g
 VP0GOn4PhlqBecVn4lF0/H+JlZXPUTEIUVvBYR0RT47Ej1uOGvGWPR4
X-Developer-Key: i=shyckless@gmail.com; a=ed25519;
 pk=pMtccVGiWES3bV+7YBFuBclkvq2n2HBHQ5azaBrK2lY=
X-Endpoint-Received: by B4 Relay for shyckless@gmail.com/default with auth_id=1498
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Suyuan Wang <stevewong@hust.edu.cn>

lgdt330x_attach() creates an I2C client with i2c_new_client_device() and
expects lgdt330x_probe() to bind to it. If the probe fails, for example
because the demod does not answer the first register read,
i2c_client_has_driver() is false and the function returns NULL. The
client device remains registered after attach fails, but the normal
release path is not reached, because lgdt330x_release() is only called
through a frontend that was never returned. The client stays until the
I2C adapter is removed.

Unregister the client before returning NULL. i2c_unregister_device()
handles an error pointer, so this also covers a failed
i2c_new_client_device().

Found with a static analysis tool and checked by hand.

Fixes: 23ba635d45f5 ("media: lgdt330x: convert it to the new I2C binding way")
Co-developed-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Suyuan Wang <stevewong@hust.edu.cn>
---
 drivers/media/dvb-frontends/lgdt330x.c | 4 +++-
 1 file changed, 3 insertions(+), 1 deletion(-)

diff --git a/drivers/media/dvb-frontends/lgdt330x.c b/drivers/media/dvb-frontends/lgdt330x.c
index d90f642e9237..15a0719c0f70 100644
--- a/drivers/media/dvb-frontends/lgdt330x.c
+++ b/drivers/media/dvb-frontends/lgdt330x.c
@@ -922,8 +922,10 @@ struct dvb_frontend *lgdt330x_attach(const struct lgdt330x_config *_config,
 	board_info.addr = demod_address;
 	board_info.platform_data = &config;
 	client = i2c_new_client_device(i2c, &board_info);
-	if (!i2c_client_has_driver(client))
+	if (!i2c_client_has_driver(client)) {
+		i2c_unregister_device(client);
 		return NULL;
+	}
 
 	return lgdt330x_get_dvb_frontend(client);
 }

-- 
2.34.1


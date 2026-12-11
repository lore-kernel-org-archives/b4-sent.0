From: Suyuan Wang <shyckless@gmail.com>
Date: Fri, 11 Dec 2026 14:13:34 +0000
Subject: [PATCH 1/5] media: dvb-core: Unregister the I2C client if
 dvb_module_probe() fails
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261211-dvb-attach-v1-1-56d466a96351@gmail.com>
References: <20261211-dvb-attach-v1-0-56d466a96351@gmail.com>
In-Reply-To: <20261211-dvb-attach-v1-0-56d466a96351@gmail.com>
To: mchehab@kernel.org, hverkuil+cisco@kernel.org
Cc: crope@iki.fi, linux-media@vger.kernel.org, linux-kernel@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796998414; l=1541;
 i=shyckless@gmail.com; s=default; h=from:subject:message-id;
 bh=8lN8Zx+74komyEBnm+uyOxF1oPPGDe9pXQmwnlMv7Bw=;
 b=wDyeyOvzhyBf9uFw7fRGd4+4XWavazRqTlMw7C5hN01IshmJAx+XooPfqbaqhxBAnfl5ikB9j
 8DtUYAOEiZkDL166IgNuN5MUGgZ3m+fzoOyRKTCBbAB/VmfANIAEjAN
X-Developer-Key: i=shyckless@gmail.com; a=ed25519;
 pk=pMtccVGiWES3bV+7YBFuBclkvq2n2HBHQ5azaBrK2lY=
X-Endpoint-Received: by B4 Relay for shyckless@gmail.com/default with auth_id=1498
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Suyuan Wang <stevewong@hust.edu.cn>

dvb_module_probe() creates an I2C client with i2c_new_client_device()
and expects the requested module to bind to it. If no driver binds, for
example because the probe of the demod or tuner fails,
i2c_client_has_driver() is false and the function frees board_info and
returns NULL. The client device remains registered after the probe
fails, but the caller can't unregister it, because dvb_module_release()
needs the client that was never returned. The client stays until the I2C
adapter is removed.

Unregister the client before returning NULL. i2c_unregister_device()
handles an error pointer, so this also covers a failed
i2c_new_client_device().

Found with a static analysis tool and checked by hand.

Fixes: 8f569c0b4e6b ("media: dvb-core: add helper functions for I2C binding")
Co-developed-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Suyuan Wang <stevewong@hust.edu.cn>
---
 drivers/media/dvb-core/dvbdev.c | 1 +
 1 file changed, 1 insertion(+)

diff --git a/drivers/media/dvb-core/dvbdev.c b/drivers/media/dvb-core/dvbdev.c
index d753d329502a..e3d6a3927d6f 100644
--- a/drivers/media/dvb-core/dvbdev.c
+++ b/drivers/media/dvb-core/dvbdev.c
@@ -1038,6 +1038,7 @@ struct i2c_client *dvb_module_probe(const char *module_name,
 	request_module(module_name);
 	client = i2c_new_client_device(adap, board_info);
 	if (!i2c_client_has_driver(client)) {
+		i2c_unregister_device(client);
 		kfree(board_info);
 		return NULL;
 	}

-- 
2.34.1


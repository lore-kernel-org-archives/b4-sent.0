From: Suyuan Wang <shyckless@gmail.com>
Subject: [PATCH 0/5] media: Unregister the I2C client when the driver
 doesn't bind
Date: Fri, 11 Dec 2026 14:13:33 +0000
Message-Id: <20261211-dvb-attach-v1-0-56d466a96351@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAA0FHGsC/yXMTQqAIBBA4avErBNUpKCrRAt/ppwWFmoRSHfPa
 vkt3iuQMBImGJoCEU9KtIUK0TZgvQ4LMnLVILnshBSCudMwnbO2ninFleXKuN71UIM94kzXNxu
 n3+kwK9r8HuC+Hxw/2rFuAAAA
X-Change-ID: 20261211-dvb-attach-4404c04bd7d7
To: mchehab@kernel.org, hverkuil+cisco@kernel.org
Cc: crope@iki.fi, linux-media@vger.kernel.org, linux-kernel@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796998414; l=1483;
 i=shyckless@gmail.com; s=default; h=from:subject:message-id;
 bh=8wEu3U/n41jXElUVziwDg2Pf8OogbCN7bvVhIMvmwDE=;
 b=kJ4R/Y18cG5DTlM7dYmV8y/+BYudG3AWvaElP7SBoynwN//RC3Vdk+VnisYFJOvqZ624gjbeK
 k1FfRSkUGt3DiXJMrM9aFw3b7F4GIq0EiZhH7t06Y+e1yC08OKpZPti
X-Developer-Key: i=shyckless@gmail.com; a=ed25519;
 pk=pMtccVGiWES3bV+7YBFuBclkvq2n2HBHQ5azaBrK2lY=
X-Endpoint-Received: by B4 Relay for shyckless@gmail.com/default with auth_id=1498
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

dvb_module_probe() and the legacy attach functions of m88ds3103,
lgdt330x, ts2020 and cxd2820r create an I2C client with
i2c_new_client_device() and return NULL if no driver binds to it, for
example because the chip doesn't answer during probe. They leave the
client registered without returning a handle through which the caller
can unregister it, so the client can remain registered until the I2C
adapter is removed.

Each patch unregisters the client before returning NULL. These are all
the places in dvb-core and dvb-frontends where this check returns NULL
right away. The board drivers that do their own I2C binding are not
changed here.

Found with a static analysis tool and checked by hand. Compile tested
on x86_64 (W=1, no new warnings); I don't have the hardware.

---
Suyuan Wang (5):
      media: dvb-core: Unregister the I2C client if dvb_module_probe() fails
      media: m88ds3103: Unregister the I2C client if attach fails
      media: lgdt330x: Unregister the I2C client if attach fails
      media: ts2020: Unregister the I2C client if attach fails
      media: cxd2820r: Unregister the I2C client if attach fails

 drivers/media/dvb-core/dvbdev.c             | 1 +
 drivers/media/dvb-frontends/cxd2820r_core.c | 4 +++-
 drivers/media/dvb-frontends/lgdt330x.c      | 4 +++-
 drivers/media/dvb-frontends/m88ds3103.c     | 4 +++-
 drivers/media/dvb-frontends/ts2020.c        | 4 +++-
 5 files changed, 13 insertions(+), 4 deletions(-)


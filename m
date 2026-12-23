From: Weidong Wang <weidongw@illinois.edu>
Date: Wed, 23 Dec 2026 16:07:00 -0600
Subject: [PATCH] iio: amplifiers: hmc425a: Fix the name of the vcc supply
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261223-kbug-l1927-v1-1-65cf674dd65f@illinois.edu>
X-B4-Tracking: v=1; b=H4sIAARGLGsC/yXMQQ5AMBBA0avIrDXRaRCuIhZag0GQVkUi7q5Yv
 sX/FziyTA7K6AJLBztelwAZR2CGZulJcBsMmGAmEZWYtO/FLAvMhU6UVinmbWoyCMFmqePzm1X
 1b+f1SGZ/D3DfD8JaGPVuAAAA
X-Change-ID: 20261223-kbug-l1927-b03b3527d5c6
To: Jonathan Cameron <jic23@kernel.org>, 
 =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 Michael Hennerich <Michael.Hennerich@analog.com>
Cc: David Lechner <dlechner@baylibre.com>, 
 Andy Shevchenko <andy@kernel.org>, linux@analog.com, 
 linux-iio@vger.kernel.org, Weidong Wang <weidongw@illinois.edu>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798063622; l=1442;
 i=weidongw@illinois.edu; s=20261108; h=from:subject:message-id;
 bh=JPUA00qNsN3iOTE1dcJ4b5fwVMyXNCtdMfx8OdcOESw=;
 b=FNj/LzUPsMosGmlE0HxQLDLNlgz+KdS+rFMLzHpbCnpRiTX9H4w0mg47WvIFmUO0euwCPzw1b
 GG6OJkO5TI8DpvLIOrvBmSSzHs9pnRYHisaUDNpVwMXBhlVy/Q8nUAX
X-Developer-Key: i=weidongw@illinois.edu; a=ed25519;
 pk=DR2S1xPEa5sELrWPfOpvUphJQ2VHC+MDc/wJavE/ifg=
X-Endpoint-Received: by B4 Relay for weidongw@illinois.edu/20261108 with auth_id=1449
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

hmc425a_probe() requests the regulator as "vcc-supply", so the
regulator core looks for a "vcc-supply-supply" property. The documented
vcc-supply is never found and its regulator is never enabled. Request
the supply as "vcc".

Found by a static analysis tool.

Fixes: a76838dfc7b7 ("iio: amplifiers: hmc425a: Add support for HMC425A attenuator")
Signed-off-by: Weidong Wang <weidongw@illinois.edu>
---
The fix and the changelog were drafted with AI assistance (Claude Code,
with a second review by OpenAI Codex), then reviewed by the submitter.

Testing:
- Compile-tested on x86_64 (allmodconfig, W=1):
  drivers/iio/amplifiers/hmc425a.o; no new warnings.
- checkpatch.pl --strict: no errors or warnings.
---
 drivers/iio/amplifiers/hmc425a.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/drivers/iio/amplifiers/hmc425a.c b/drivers/iio/amplifiers/hmc425a.c
index 85bfc8dcc5fb..39b4da82abb8 100644
--- a/drivers/iio/amplifiers/hmc425a.c
+++ b/drivers/iio/amplifiers/hmc425a.c
@@ -377,7 +377,7 @@ static int hmc425a_probe(struct platform_device *pdev)
 		return -ENODEV;
 	}
 
-	ret = devm_regulator_get_enable(&pdev->dev, "vcc-supply");
+	ret = devm_regulator_get_enable(&pdev->dev, "vcc");
 	if (ret)
 		return ret;
 

---
base-commit: 440601bacbd62b066707d2ed517be311be9874d0
change-id: 20261223-kbug-l1927-b03b3527d5c6

Best regards,
--  
Weidong Wang <weidongw@illinois.edu>


From: Fil Dunsky <filipp.dunsky@gmail.com>
Date: Mon, 14 Dec 2026 08:06:06 +0300
Subject: [PATCH v4 3/3] MAINTAINERS: Add Cortina Systems CS7542 TRNG
 support
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-b4-cs7542-trng-v4-3-c713bc231b9d@gmail.com>
References: <20261214-b4-cs7542-trng-v4-0-c713bc231b9d@gmail.com>
In-Reply-To: <20261214-b4-cs7542-trng-v4-0-c713bc231b9d@gmail.com>
To: Olivia Mackall <olivia@selenic.com>, 
 Herbert Xu <herbert@gondor.apana.org.au>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: =?utf-8?q?Uwe_Kleine-K=C3=B6nig?= <u.kleine-koenig@baylibre.com>, 
 linux-crypto@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-kernel@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797224764; l=855;
 i=filipp.dunsky@gmail.com; s=20260930; h=from:subject:message-id;
 bh=EjSop3EU11ozksP7HFUUBwR7o6iSG6mV6UfR/zgMJpk=;
 b=ZrDDjEKTMQ/G9q5I85tcX0Cf/ei39ekLFKNmCDYR5rD4qIxvflAhoi+wYrH/zWtnQegwtUq4Y
 oSzsY/mMNqcAxwBi7hrj9Fs4Cv9wToosZTPhfVPEbNPupSeSrRKXl+1
X-Developer-Key: i=filipp.dunsky@gmail.com; a=ed25519;
 pk=JAYP8e2rJ54DHOmhNtXud8rl1igAaAXoOHxtJmVXI1g=
X-Endpoint-Received: by B4 Relay for filipp.dunsky@gmail.com/20260930 with auth_id=1085
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Route changes to the CS7542 random number generator driver and binding
to their subsystem mailing list and the platform maintainer.

Signed-off-by: Fil Dunsky <filipp.dunsky@gmail.com>
---
 MAINTAINERS | 7 +++++++
 1 file changed, 7 insertions(+)

diff --git a/MAINTAINERS b/MAINTAINERS
index 38fdab4554c6..ff17c8e65cdd 100644
--- a/MAINTAINERS
+++ b/MAINTAINERS
@@ -6909,6 +6909,13 @@ S:	Maintained
 F:	Documentation/hwmon/corsair-psu.rst
 F:	drivers/hwmon/corsair-psu.c
 
+CORTINA SYSTEMS CS7542 RANDOM NUMBER GENERATOR
+M:	Fil Dunsky <filipp.dunsky@gmail.com>
+L:	linux-crypto@vger.kernel.org
+S:	Maintained
+F:	Documentation/devicetree/bindings/rng/cortina,cs7542-trng.yaml
+F:	drivers/char/hw_random/cs75xx-trng.c
+
 COUNTER SUBSYSTEM
 M:	William Breathitt Gray <wbg@kernel.org>
 L:	linux-iio@vger.kernel.org

-- 
2.53.0


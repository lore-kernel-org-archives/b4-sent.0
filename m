From: Fil Dunsky <filipp.dunsky@gmail.com>
Subject: [PATCH v4 0/3] hwrng: Add Cortina Systems CS7542 TRNG support
Date: Mon, 14 Dec 2026 08:06:03 +0300
Message-Id: <20261214-b4-cs7542-trng-v4-0-c713bc231b9d@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/3XNQQ6CMBQE0KuYrq3p/61IXXkP44KWD9QImBYJx
 nB3C5pINC4nmTfzYIG8o8D2qwfz1Lvg2iYGtV4xW2VNSdzlMTMUmACg5EZxG3ZbhbzzTckhA6M
 LsLnUyCK6eircMA8eT68cbuZMtptWpkblQtf6+/zYw9T7O94DF1xjrovCEm0lHMo6c5eNbWs2j
 fe45OqHY+QCNGq5M0oZ+ubyw1Ho2Q7D28po42WapkQJ5WJpx3F8Ah08v6M5AQAA
X-Change-ID: 20261123-b4-cs7542-trng-1a1b9f1cd392
To: Olivia Mackall <olivia@selenic.com>, 
 Herbert Xu <herbert@gondor.apana.org.au>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: =?utf-8?q?Uwe_Kleine-K=C3=B6nig?= <u.kleine-koenig@baylibre.com>, 
 linux-crypto@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-kernel@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797224764; l=2112;
 i=filipp.dunsky@gmail.com; s=20260930; h=from:subject:message-id;
 bh=hJwmsYJO1JKIFRJMjOECQZ+ryKBDFKAaX5qo+ne03kk=;
 b=TxFr9+gfa077HOo1GtDB3k8VdMZM8lhwN/C92F9pbMSopEdmh+UKxXU/WMAhzL9n45w4JrZu/
 BVJRBRPQGILDSZRrTdR80NjTftcVzcNn7hlbYpL+0XK7Su6YI7Vx7Qe
X-Developer-Key: i=filipp.dunsky@gmail.com; a=ed25519;
 pk=JAYP8e2rJ54DHOmhNtXud8rl1igAaAXoOHxtJmVXI1g=
X-Endpoint-Received: by B4 Relay for filipp.dunsky@gmail.com/20260930 with auth_id=1085
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series adds the binding and driver for the hardware random
number generator on the Cortina CS7542 A1. The series applies independently
of the CS75xx platform and clock patches. The board DT must provide
a phandle to the global syscon for the driver to probe.

Changes since v3
- Finish any outstanding GEN_NEW before requesting a reseed.
- Keep an unfinished reseed pending for the next operation.
- Sleep between polls on blocking reads. For nonblocking reads,
  check the status once and retain the request if it is still busy.
- Move the MAINTAINERS entry under Cortina Systems to avoid a
  conflict with the new ARM platform entry.
- Add module authorship and rebase on v7.4-rc7.

I built the ARM driver on v7.4-rc7. On an earlier build I tested 64
transitions from a busy GEN_NEW request through initialization to
subsequent reads on the Almond+. I also read from /dev/hwrng.
The reseed timeout was tested with a register model.

I tested this driver in a v7.4-rc6 RAM boot on the Almond+ with the
local board DT. In 64 iterations, a nonblocking read of /dev/hwrng
returned EAGAIN and the following blocking read returned all 64
requested bytes. This exercise covered the userspace read path.

OpenAI Codex assisted with the changes and tests.

Previous revision: https://lore.kernel.org/all/20261209-cs75xx-trng-v3-0-e53888ee6ed0@gmail.com/

---
Fil Dunsky (3):
      dt-bindings: rng: Add Cortina Systems CS7542 TRNG
      hwrng: Add Cortina Systems CS7542 TRNG driver
      MAINTAINERS: Add Cortina Systems CS7542 TRNG support

 .../bindings/rng/cortina,cs7542-trng.yaml          |  43 +++++
 MAINTAINERS                                        |   7 +
 drivers/char/hw_random/Kconfig                     |  11 ++
 drivers/char/hw_random/Makefile                    |   1 +
 drivers/char/hw_random/cs75xx-trng.c               | 200 +++++++++++++++++++++
 5 files changed, 262 insertions(+)
---
base-commit: 0c2bc7e77f8a46125d6da37a048612fe7dd4be24
change-id: 20261123-b4-cs7542-trng-1a1b9f1cd392

Best regards,
--  
Fil Dunsky <filipp.dunsky@gmail.com>


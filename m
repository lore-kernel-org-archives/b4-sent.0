From: Weidong Wang <weidongw@illinois.edu>
Date: Sun, 13 Dec 2026 17:49:44 -0600
Subject: [PATCH] iio: temperature: mlx90635: Reject zero emissivity
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-kbug-l2491b-v1-1-648cc6fcc0c0@illinois.edu>
X-B4-Tracking: v=1; b=H4sIABcvH2sC/yXMQQ5AMBBA0avIrDXREglXEQvtDAYpaRFJ4+6K5
 Vv8H8CTY/JQJwEcnex5tREyTcCMnR1IMEaDylQplczFrI9BLKqopBY9YoeYFwa1gVhsjnq+vlv
 T/vaHnsjs7wLu+wGvtVpGbwAAAA==
X-Change-ID: 20261213-kbug-l2491b-fddadd34cdbc
To: Crt Mori <cmo@melexis.com>, Jonathan Cameron <jic23@kernel.org>
Cc: David Lechner <dlechner@baylibre.com>, 
 =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 Andy Shevchenko <andy@kernel.org>, linux-iio@vger.kernel.org, 
 Weidong Wang <weidongw@illinois.edu>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797205783; l=1755;
 i=weidongw@illinois.edu; s=20261108; h=from:subject:message-id;
 bh=m2zrz4Eytyp5tn4toFKDDCd11no8n5/UBEGwNID6SAU=;
 b=DjFj/6t4hyvL5umyr1SIUUthWoL3qoThiD+sPsaCD5jy/S1UsI1MLBITjIu1ILnqP3HEpTgq6
 ZrAwsymGO3jDPYOuGHN6dVugRc25EQjto0xCdV1bZnwUsbkSCx8by6G
X-Developer-Key: i=weidongw@illinois.edu; a=ed25519;
 pk=DR2S1xPEa5sELrWPfOpvUphJQ2VHC+MDc/wJavE/ifg=
X-Endpoint-Received: by B4 Relay for weidongw@illinois.edu/20261108 with auth_id=1449
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

mlx90635_write_raw() accepts emissivity values below 0.001, which are
stored as 0. The object temperature calculation then divides by a value
proportional to the emissivity, so the next object temperature read
triggers a divide by zero and an oops.

Reject emissivity values that would be stored as 0.

Found by a static analysis tool.

Fixes: a1d1ba5e1c28 ("iio: temperature: mlx90635 MLX90635 IR Temperature sensor")
Signed-off-by: Weidong Wang <weidongw@illinois.edu>
---
The fix and the changelog were drafted with AI assistance (Claude Code,
with a second review by OpenAI Codex), then reviewed by the submitter.

Testing:
- Compile-tested on x86_64 (allmodconfig, W=1):
  drivers/iio/temperature/mlx90635.o; no new warnings.
- checkpatch.pl --strict: no errors or warnings.
---
 drivers/iio/temperature/mlx90635.c | 4 ++--
 1 file changed, 2 insertions(+), 2 deletions(-)

diff --git a/drivers/iio/temperature/mlx90635.c b/drivers/iio/temperature/mlx90635.c
index 48c760c980f3..1d693bea2cf3 100644
--- a/drivers/iio/temperature/mlx90635.c
+++ b/drivers/iio/temperature/mlx90635.c
@@ -765,9 +765,9 @@ static int mlx90635_write_raw(struct iio_dev *indio_dev,
 
 	switch (mask) {
 	case IIO_CHAN_INFO_CALIBEMISSIVITY:
-		/* Confirm we are within 0 and 1.0 */
+		/* Confirm we are within 0.001 and 1.0, zero is used as divisor */
 		if (val < 0 || val2 < 0 || val > 1 ||
-		    (val == 1 && val2 != 0))
+		    (val == 1 && val2 != 0) || (val == 0 && val2 < 1000))
 			return -EINVAL;
 		data->emissivity = val * 1000 + val2 / 1000;
 		return 0;

---
base-commit: 440601bacbd62b066707d2ed517be311be9874d0
change-id: 20261213-kbug-l2491b-fddadd34cdbc

Best regards,
--  
Weidong Wang <weidongw@illinois.edu>


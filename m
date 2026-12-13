From: Weidong Wang <weidongw@illinois.edu>
Date: Sun, 13 Dec 2026 17:49:38 -0600
Subject: [PATCH] iio: temperature: mlx90632: Reject zero emissivity
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-kbug-l2491-v1-1-142eceb8bbe1@illinois.edu>
X-B4-Tracking: v=1; b=H4sIABEvH2sC/yXMwQ5EMBCA4VeROW+TzhDCq2wc2hoMwqZFJOLdl
 T1+h/8/IbAXDlAlJ3jeJcgyR+AnAdebuWMlTTSQphwJUzXarVMTZSUqYm0xM4V2WEIMfp5bOd7
 Zt/47bHZgtz4HuK4bchWrhG4AAAA=
X-Change-ID: 20261213-kbug-l2491-2e0b14a70c19
To: Jonathan Cameron <jic23@kernel.org>
Cc: Crt Mori <cmo@melexis.com>, David Lechner <dlechner@baylibre.com>, 
 =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 Andy Shevchenko <andy@kernel.org>, linux-iio@vger.kernel.org, 
 Weidong Wang <weidongw@illinois.edu>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797205777; l=1744;
 i=weidongw@illinois.edu; s=20261108; h=from:subject:message-id;
 bh=2KIU64IVSSubm3fX18eGEkeVjd+ohIkJJZVLDRdugiY=;
 b=WQ20AU7V0BfTzNf3AJqYtnG6236Ip0G351U3VCfKB0gXb324+SeU8Dab+nzfY/TCJ1o8GSOrI
 0542v7D8TxGC2E56gUc3D0gktokcddysX7pYKWQWjfbN3k+Hd+NOuxX
X-Developer-Key: i=weidongw@illinois.edu; a=ed25519;
 pk=DR2S1xPEa5sELrWPfOpvUphJQ2VHC+MDc/wJavE/ifg=
X-Endpoint-Received: by B4 Relay for weidongw@illinois.edu/20261108 with auth_id=1449
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

mlx90632_write_raw() accepts emissivity values below 0.001, which are
stored as 0. The object temperature calculation then divides by a
value proportional to the emissivity, so the next object temperature
read triggers a divide by zero and an oops.

Reject emissivity values that would be stored as 0.

Found by a static analysis tool.

Fixes: c87742abfc80 ("iio: temperature: Adding support for MLX90632")
Signed-off-by: Weidong Wang <weidongw@illinois.edu>
---
The fix and the changelog were drafted with AI assistance (Claude Code,
with a second review by OpenAI Codex), then reviewed by the submitter.

Testing:
- Compile-tested on x86_64 (allmodconfig, W=1):
  drivers/iio/temperature/mlx90632.o; no new warnings.
- checkpatch.pl --strict: no errors or warnings.
---
 drivers/iio/temperature/mlx90632.c | 4 ++--
 1 file changed, 2 insertions(+), 2 deletions(-)

diff --git a/drivers/iio/temperature/mlx90632.c b/drivers/iio/temperature/mlx90632.c
index 74ae36f74e8b..4ddce22046bf 100644
--- a/drivers/iio/temperature/mlx90632.c
+++ b/drivers/iio/temperature/mlx90632.c
@@ -1058,9 +1058,9 @@ static int mlx90632_write_raw(struct iio_dev *indio_dev,
 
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
change-id: 20261213-kbug-l2491-2e0b14a70c19

Best regards,
--  
Weidong Wang <weidongw@illinois.edu>


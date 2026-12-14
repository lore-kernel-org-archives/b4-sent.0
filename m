From: Maoyi Xie <maoyixie.tju@gmail.com>
Date: Mon, 14 Dec 2026 14:44:02 +0800
Subject: [PATCH 2/8] iio: temperature: mlx90614: fix the IIR code written
 on the MLX90615
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-iio-register-value-checks-v1-2-2b1df35ea10b@gmail.com>
References: <20261214-iio-register-value-checks-v1-0-2b1df35ea10b@gmail.com>
In-Reply-To: <20261214-iio-register-value-checks-v1-0-2b1df35ea10b@gmail.com>
To: Jonathan Cameron <jic23@kernel.org>
Cc: =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 Andy Shevchenko <andy@kernel.org>, Denis Rastyogin <gerben@altlinux.org>, 
 Nishant Malpani <nish.malpani25@gmail.com>, 
 David Lechner <dlechner@baylibre.com>, 
 Michael Hennerich <Michael.Hennerich@analog.com>, 
 Crt Mori <cmo@melexis.com>, Antoniu Miclaus <antoniu.miclaus@analog.com>, 
 Jagath Jog J <jagathjog1996@gmail.com>, Maoyi Xie <maoyixie.tju@gmail.com>, 
 Marcelo Schmitt <marcelo.schmitt@analog.com>, 
 Marek Vasut <marek.vasut@mailbox.org>, 
 Jean-Baptiste Maneyrol <jean-baptiste.maneyrol@tdk.com>, linux@analog.com, 
 linux-iio@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797230640; l=1598;
 i=maoyixie.tju@gmail.com; s=20261205; h=from:subject:message-id;
 bh=T9gPfP7onTfIY+RiwzttYu26xyMGl5LSVsC4tbGUdw0=;
 b=AUEPMdiZ+06huDyJfgYek7l0Rf4pzwq3HaQouu9GyEtaLXUfRFazhB9Mac+/99d8SgLlkDBpM
 2ZIRQMjAZy+D8u2zO9Os/YlKy9on/D/+nR2tnzL4H5NHEV3EHHn+cOE
X-Developer-Key: i=maoyixie.tju@gmail.com; a=ed25519;
 pk=ydzJ0f1uQvj5L6EhJ06HNQgqdJc9AbK3VpVFt+TW8R8=
X-Endpoint-Received: by B4 Relay for maoyixie.tju@gmail.com/20261205 with auth_id=1755
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On the MLX90615, iir_values[0] holds the rate of IIR code 1, since code
0 is forbidden. mlx90614_read_raw() reads code c from iir_values[c - 1].
mlx90614_iir_search() starts its search at index 1 and writes the index
itself as the code.

Writing 0.5 Hz stores code 1, which is 5 Hz. Writing 5 Hz fails with
-EINVAL, although read_avail lists it. Writing 0 matches the unused
last element and stores code 7.

Compare the value with iir_values[i - iir_valid_offset], as the read
path does. A write of 0 then fails with -EINVAL, as on the MLX90614.
The MLX90614 has an offset of 0 and does not change.

Fixes: 7699e975e54a ("iio: mlx90614: Add MLX90615 support")
Cc: stable@vger.kernel.org
Signed-off-by: Maoyi Xie <maoyixie.tju@gmail.com>
---
Noticed during an LLM-assisted review of mlx90614_iir_search().
Reproduced in a userspace harness. Not tested on hardware.

I used an LLM to help write the harness and this patch.
---
 drivers/iio/temperature/mlx90614.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/drivers/iio/temperature/mlx90614.c b/drivers/iio/temperature/mlx90614.c
index 4f79da1f905e..df7dacc59fde 100644
--- a/drivers/iio/temperature/mlx90614.c
+++ b/drivers/iio/temperature/mlx90614.c
@@ -154,7 +154,7 @@ static inline s32 mlx90614_iir_search(const struct i2c_client *client,
 	for (i = chip_info->iir_valid_offset;
 	     i < ARRAY_SIZE(chip_info->iir_values);
 	     i++) {
-		if (value == chip_info->iir_values[i])
+		if (value == chip_info->iir_values[i - chip_info->iir_valid_offset])
 			break;
 	}
 

-- 
2.34.1


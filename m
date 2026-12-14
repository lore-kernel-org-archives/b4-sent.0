From: Maoyi Xie <maoyixie.tju@gmail.com>
Date: Mon, 14 Dec 2026 14:44:03 +0800
Subject: [PATCH 3/8] iio: temperature: mlx90614: check the IIR code in
 mlx90614_read_raw()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-iio-register-value-checks-v1-3-2b1df35ea10b@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797230640; l=1521;
 i=maoyixie.tju@gmail.com; s=20261205; h=from:subject:message-id;
 bh=MvKcviUEVwvgo6rOihJP00RNKMLC1JlDbfrRovqq0Yo=;
 b=/gc0T9IpXG+9xsGoHIQRZVij+2B3BqIkR/n/tRffTHYSMsXt+uNdE2OGRazoPUTrFMCk+boxq
 h/oD+KX0zqdC8jEYFD9LO56LRlvq5axvT5+Qb/FSoBfEVxt4fm44zol
X-Developer-Key: i=maoyixie.tju@gmail.com; a=ed25519;
 pk=ydzJ0f1uQvj5L6EhJ06HNQgqdJc9AbK3VpVFt+TW8R8=
X-Endpoint-Received: by B4 Relay for maoyixie.tju@gmail.com/20261205 with auth_id=1755
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

mlx90614_read_raw() reads the IIR code from the EEPROM config register
and subtracts iir_valid_offset to index iir_values[]. On the MLX90615
the offset is 1, since code 0 is forbidden. A code of 0 wraps the u8
index to 255 and reads past the end of iir_values[]. The driver only
writes codes 1 to 7 in mlx90614_iir_search(), so this needs a chip or
bus that returns a value it should not.

Check the code against iir_valid_offset and return -ERANGE.

Signed-off-by: Maoyi Xie <maoyixie.tju@gmail.com>
---
Found with a CodeQL-based static analysis tool that we are developing.
Reproduced in a userspace harness under UBSan. Not tested on hardware.

I used an LLM to help write the harness and this patch.
---
 drivers/iio/temperature/mlx90614.c | 6 ++++--
 1 file changed, 4 insertions(+), 2 deletions(-)

diff --git a/drivers/iio/temperature/mlx90614.c b/drivers/iio/temperature/mlx90614.c
index df7dacc59fde..866e2748949d 100644
--- a/drivers/iio/temperature/mlx90614.c
+++ b/drivers/iio/temperature/mlx90614.c
@@ -327,8 +327,10 @@ static int mlx90614_read_raw(struct iio_dev *indio_dev,
 		if (ret < 0)
 			return ret;
 
-		idx = field_get(chip_info->iir_config_mask, ret) -
-		      chip_info->iir_valid_offset;
+		idx = field_get(chip_info->iir_config_mask, ret);
+		if (idx < chip_info->iir_valid_offset)
+			return -ERANGE;
+		idx -= chip_info->iir_valid_offset;
 
 		*val = chip_info->iir_values[idx] / 100;
 		*val2 = (chip_info->iir_values[idx] % 100) * 10000;

-- 
2.34.1


From: Maoyi Xie <maoyixie.tju@gmail.com>
Date: Mon, 14 Dec 2026 14:44:06 +0800
Subject: [PATCH 6/8] iio: imu: adis16475: check FILT_CTRL in
 adis16475_get_filter()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-iio-register-value-checks-v1-6-2b1df35ea10b@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797230640; l=1527;
 i=maoyixie.tju@gmail.com; s=20261205; h=from:subject:message-id;
 bh=LB41G/k1kBjwMdSXPDc0EpLzhA0y62l9Hs/cu/YSJMk=;
 b=EqhpR6gaY0PbcKe/cnEg/V2r0OG0U2ASAZBEc/hwbqyImInxz6WvWqiDOtkhuHI+v9+BChozo
 q5QFM8YMP0iD76RspTVeLbaeegBbja+QNk9W4oaYc9j3dCpnkKc0f/R
X-Developer-Key: i=maoyixie.tju@gmail.com; a=ed25519;
 pk=ydzJ0f1uQvj5L6EhJ06HNQgqdJc9AbK3VpVFt+TW8R8=
X-Endpoint-Received: by B4 Relay for maoyixie.tju@gmail.com/20261205 with auth_id=1755
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

adis16475_get_filter() reads FILT_CTRL and uses its 3-bit filter size
code as an index into adis16475_3db_freqs[] without a check. The table
has seven entries, so code 7 reads past its end. The driver only writes
codes 0 to 6 in adis16475_set_filter(). The data sheets of ADIS16500,
ADIS16505 and ADIS16507 give the same range.

Extract the code with FIELD_GET(), check it against the table size and
return -ERANGE.

Signed-off-by: Maoyi Xie <maoyixie.tju@gmail.com>
---
Found with a CodeQL-based static analysis tool that we are developing.
Reproduced in a userspace harness under ASan and UBSan. Not tested on
hardware.

I used an LLM to help write the harness and this patch.
---
 drivers/iio/imu/adis16475.c | 7 +++++--
 1 file changed, 5 insertions(+), 2 deletions(-)

diff --git a/drivers/iio/imu/adis16475.c b/drivers/iio/imu/adis16475.c
index 44520d9216a2..75214e4ce911 100644
--- a/drivers/iio/imu/adis16475.c
+++ b/drivers/iio/imu/adis16475.c
@@ -417,13 +417,16 @@ static int adis16475_get_filter(struct adis16475 *st, u32 *filter)
 {
 	u16 filter_sz;
 	int ret;
-	const int mask = ADIS16475_FILT_CTRL_MASK;
 
 	ret = adis_read_reg_16(&st->adis, ADIS16475_REG_FILT_CTRL, &filter_sz);
 	if (ret)
 		return ret;
 
-	*filter = adis16475_3db_freqs[filter_sz & mask];
+	filter_sz = FIELD_GET(ADIS16475_FILT_CTRL_MASK, filter_sz);
+	if (filter_sz >= ARRAY_SIZE(adis16475_3db_freqs))
+		return -ERANGE;
+
+	*filter = adis16475_3db_freqs[filter_sz];
 
 	return 0;
 }

-- 
2.34.1


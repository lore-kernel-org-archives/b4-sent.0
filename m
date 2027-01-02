From: Joseph Morse <still_@mailum.com>
Subject: [PATCH 0/3] iio: use guard(mutex) and scoped_guard() for locking
Date: Sat, 02 Jan 2027 12:25:48 -0500
Message-Id: <20270102-iio-guard-mutex-series-v1-0-53fb28228eef@mailum.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIABwzOWsC/yXMQQqAIBBA0avErBswo8KuEi3MpppFGloRiHdPa
 vkX70cI5JkC9EUETzcHdjZHVRZgNm1XQp5zgxSyE5WQyOxwvbSfcb9OevD3KGvVNa3RUy0UZHx
 4Wvj5xsOY0guyDWfHaAAAAA==
X-Change-ID: 20270102-iio-guard-mutex-series-239756cab309
To: =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 Michael Hennerich <Michael.Hennerich@analog.com>, 
 Jonathan Cameron <jic23@kernel.org>, David Lechner <dlechner@baylibre.com>, 
 Andy Shevchenko <andy@kernel.org>, Andreas Klinger <ak@it-klinger.de>
Cc: linux@analog.com, linux-iio@vger.kernel.org, 
 Joseph Morse <still_@mailum.com>
X-Mailer: b4 0.14.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798910767; l=863;
 i=still_@mailum.com; h=from:subject:message-id;
 bh=rVCp+fq4c4OVPAPSxMPebb7hSjKeoXjAjsI12HO0LG4=;
 b=77Q4FTTeQ7ZoJQHPx5mSLWaFFaZT7/ZeDfxaAyQ1/IflHsh3Olod42UUVt6TB5FFy+xSRN2tm
 1lmovRWJ1WgAqFSnf6bNtbdKemTKIxIAPGl/m0fwvJCCsScq506oQT2
X-Developer-Key: i=still_@mailum.com; a=ed25519;
 pk=d7bcGc+qnTDxWd1aJoR3V3NFdLQI+2CPCFcfY0+641o=
X-Endpoint-Received: by B4 Relay for still_@mailum.com/default with auth_id=2077
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Convert manual mutex_lock() and mutex_unlock() pairs in three IIO
drivers (hmc425a, ad2s90, and srf08) to guard(mutex) and scoped_guard().

Signed-off-by: Joseph Morse <still_@mailum.com>
---
Joseph Morse (3):
      iio: resolver: ad2s90: use guard(mutex) for locking
      iio: proximity: srf08: use guard(mutex) and scoped_guard() for locking
      iio: amplifiers: hmc425a: use guard(mutex) and scoped_guard() for locking

 drivers/iio/amplifiers/hmc425a.c | 42 +++++++++++++++++++---------------------
 drivers/iio/proximity/srf08.c    | 27 +++++++++-----------------
 drivers/iio/resolver/ad2s90.c    | 12 +++++-------
 3 files changed, 34 insertions(+), 47 deletions(-)
---
base-commit: 7fb701e686ca2395cb196a473617499557d0e56c
change-id: 20270102-iio-guard-mutex-series-239756cab309

Abra cadabra,
-- 
Joseph Morse <still_@mailum.com>


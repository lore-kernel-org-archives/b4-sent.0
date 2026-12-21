From: Fabio Forni <development@redaril.me>
Subject: [PATCH v3 0/2] iio: afe: rescale: Get driver data using
 platform_get_match_data()
Date: Mon, 21 Dec 2026 22:30:52 +0100
Message-Id: <20261221-iio_rescale_platform_ids-v3-0-e4e6dc9f15b3@redaril.me>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/43NTQqDMBBA4auEWZuSialWV71HKRKSSR3wj0SkR
 bx70U3ppnT7Ft9bIVFkSlCLFSItnHgcoBZ5JsC1dniQZA+1AK10gUpdJPPYRErOdtRMnZ3DGPu
 GfZLKa1t666rSWMgETJECPw/6ds8EtJzmMb6O04J7/QNdUKJUWAV0aIzS+hrJ28jdqSfY1UV/J
 NS/JC2VNC4/ByycCWX5JW3b9gaMlOPzCwEAAA==
X-Change-ID: 20261008-iio_rescale_platform_ids-0d2a7dac974a
To: Greg Kroah-Hartman <gregkh@linuxfoundation.org>, 
 "Rafael J. Wysocki" <rafael@kernel.org>, Danilo Krummrich <dakr@kernel.org>, 
 Johan Hovold <johan@kernel.org>, Peter Rosin <peda@lysator.liu.se>, 
 Jonathan Cameron <jic23@kernel.org>, David Lechner <dlechner@baylibre.com>, 
 =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 Andy Shevchenko <andy@kernel.org>
Cc: driver-core@lists.linux.dev, linux-kernel@vger.kernel.org, 
 linux-iio@vger.kernel.org, Fabio Forni <development@redaril.me>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=openpgp-sha256; l=1937;
 i=development@redaril.me; h=from:subject:message-id;
 bh=bnEuXQW+/N5HEtqbGyuAe4oY/NEbKRKslC2A+8dyWYI=;
 b=owGbwMvMwCXWeKho1tqFWemMp9WSGLI1Z/XHO2+8wyPD/WnG1aRpPctrTs1qjK0K8y6+uMUl7
 MOEtl8fOkpZGMS4GGTFFFn+Oxlt6jYzMbrVL1ELM4eVCWQIAxenAEzk32tGht+Cv27PW9vIG7NK
 3ffhzZt7j6t+NaxTODJLyPDfxq5z76oZGXYc0THd+zXdaTX/tQ9S2/8YzY1P29+TENQU+2CbqMn
 xM/wA
X-Developer-Key: i=development@redaril.me; a=openpgp;
 fpr=FF4232B28B363432DA8F187D81C2729AADA16A67
X-Endpoint-Received: by B4 Relay for development@redaril.me/default with auth_id=1033
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add a new helper to get data when drivers are bound using platform_device
plus swnodes, that typically happens when such drivers are dynamically
instantiated.

As swnodes do not implement device_get_match_data(), a fallback mechanism
is needed to access driver_data inside platform_device_id structs. While
drivers can have such logic locally, Andy Shevchenko suggested to add a
global helper for this situation. See discussion in v1. 

v1 was about adding the logic above in iio-rescale: the same goal applies
to this revision. iio-rescale is modified to call the new
platform_get_match_data() helper.

Signed-off-by: Fabio Forni <development@redaril.me>
---
Changes in v3:
- Name the return variable "match" inside platform_get_match_data()
- Mention similar helpers in the commit that adds platform_get_match_data()
- Make platform_get_match_data() return NULL on error like similar helpers
- Return a probe error in iio-rescale.c if no match data was found
- Minor formatting in iio-rescale.c
- Link to v2: https://lore.kernel.org/r/20261128-iio_rescale_platform_ids-v2-0-4c35f16c4f77@redaril.me

Changes in v2:
- Add platform_get_match_data()
- Use platform_get_match_data() in iio-rescale
- Use imperative mood throughout commits and cover letter
- Link to v1: https://lore.kernel.org/r/20261008-iio_rescale_platform_ids-v1-1-019f1c144022@redaril.me

---
Fabio Forni (2):
      drivers: core: platform: Add platform_get_match_data() helper
      iio: afe: iio-rescale: Add platform IDs

 drivers/base/platform.c         | 28 ++++++++++++++++++++++++++++
 drivers/iio/afe/iio-rescale.c   | 30 +++++++++++++++++++++++++++++-
 include/linux/platform_device.h |  2 ++
 3 files changed, 59 insertions(+), 1 deletion(-)
---
base-commit: af48817af8c20ab2cf3ab5f93a104ed77efbff23
change-id: 20261008-iio_rescale_platform_ids-0d2a7dac974a

Best regards,
-- 
Fabio Forni <development@redaril.me>


From: Suyuan Wang <shyckless@gmail.com>
Subject: [PATCH 0/2] iio: light: Disable runtime PM if
 iio_device_register() fails
Date: Thu, 10 Dec 2026 12:42:39 +0000
Message-Id: <20261210-iio-light-rpm-v1-0-db850400d4e0@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAECeGmsC/yXMTQqAIBBA4avErBtQF0pdJVqUjTXRH1oRhHfPa
 vkt3rshkGcKUGY3eDo58LokyDwDOzRLT8hdMiihtFRSIPOKE/fDjn6b0ejONFq4QhqC1GyeHF/
 fr6p/h6Mdye7vBGJ8AD32hXRxAAAA
X-Change-ID: 20261210-iio-light-rpm-76d7a60f917e
To: jic23@kernel.org
Cc: sozdayvek@gmail.com, dlechner@baylibre.com, andy@kernel.org, 
 nuno.sa@analog.com, linux-kernel@vger.kernel.org, linux-iio@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796906560; l=1334;
 i=shyckless@gmail.com; s=default; h=from:subject:message-id;
 bh=5yQRWn57dm/b0YMlUcLGRB5rCfSA9shcPwz26Ir3u9k=;
 b=w8D+1jd2lChVoBX/TGrve7njNE1cJDu6uBGNccLJ8dvwShl3PTLgecbsJ2dRg7OEc1uHHrzym
 OBM52pF++rEC+e5415jLCe/dF80oy8pSylx6CJ8yJrKAj2lU0V+idt/
X-Developer-Key: i=shyckless@gmail.com; a=ed25519;
 pk=pMtccVGiWES3bV+7YBFuBclkvq2n2HBHQ5azaBrK2lY=
X-Endpoint-Received: by B4 Relay for shyckless@gmail.com/default with auth_id=1498
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

isl29028 and us5182d enable runtime PM and then register the IIO
device. If the registration fails, probe returns with runtime PM still
enabled, which can cause an unbalanced pm_runtime_enable() warning or
make a subsequent probe fail. Both patches disable it again, like the
remove() callbacks do.

Stepan Ionichev previously proposed converting these drivers to
devm_pm_runtime_enable() to fix the same probe error paths [1][2].
Jonathan asked for more work there to avoid mixing devm and goto based
cleanup, and there has been no new version since. This series keeps the existing manual runtime PM
management and only adds the missing cleanup on registration failure.

[1] https://lore.kernel.org/all/184ef63b17643278dde6b9c15a9d6d1defd9d7c1.1780050609.git.sozdayvek@gmail.com/
[2] https://lore.kernel.org/all/ba9abb34df8a0b16015817c44bd4a22d53d2c065.1780051096.git.sozdayvek@gmail.com/

Found with a static analysis tool and checked by hand. Compile tested
on x86_64 (W=1); I don't have the hardware.

---
Suyuan Wang (2):
      iio: light: isl29028: Disable runtime PM if iio_device_register() fails
      iio: light: us5182d: Disable runtime PM if iio_device_register() fails

 drivers/iio/light/isl29028.c | 1 +
 drivers/iio/light/us5182d.c  | 5 ++++-
 2 files changed, 5 insertions(+), 1 deletion(-)


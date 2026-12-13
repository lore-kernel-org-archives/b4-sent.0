From: Sourajyoti Basak <wiz28@protonmail.com>
Subject: [PATCH 0/2] platform/x86: ideapad-laptop: Add battery temperature
 and manufacture date
Date: Sun, 13 Dec 2026 23:20:23 +0530
Message-Id: <20261213-ideapad-battery-temp-v1-0-af629d1e50ba@protonmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQqDMBBG4avIrA04kSr0KuIiJr91BDUkaVHEu
 5u2y2/x3kkRQRDpWZwU8JEo25rBZUF2MusLSlw26Uo3rLnOhPHGqcGkhHCohMUrtO1oH8xcWUc
 59QGj7L9t1/8d38MMm74vuq4b9spqPngAAAA=
X-Change-ID: 20261213-ideapad-battery-temp-e77fc51110cd
To: Mark Pearson <mpearson-lenovo@squebb.ca>, 
 "Derek J. Clark" <derekjohn.clark@gmail.com>, Rong Zhang <i@rong.moe>, 
 Ike Panhc <ikepanhc@gmail.com>, Hans de Goede <hansg@kernel.org>, 
 =?utf-8?q?Ilpo_J=C3=A4rvinen?= <ilpo.jarvinen@linux.intel.com>
Cc: platform-driver-x86@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Sourajyoti Basak <wiz28@protonmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=1025; i=wiz28@protonmail.com;
 h=from:subject:message-id; bh=4u25OlVwT6qvZsIGC8VviRTfJv2EeYmUsw7SF1qVaw4=;
 b=owEBbQKS/ZANAwAKAVFIHiywO/RaAcsmYgBrHtrk23JTTGXLOZ/S3XXiEW62P/m/96ib+2iBI
 mQa2DHboG+JAjMEAAEKAB0WIQQgHAwNVCJBw6uKChlRSB4ssDv0WgUCax7a5AAKCRBRSB4ssDv0
 Wo7cD/9mvc1M+xaH5aLuwbZt5GT2TMKWxJu+T07BDbWzfS6WZVgf50/TcbnMyitoIn4xsctLrmC
 JZyNw2kmfVbha9FAVRk0waVFhYYHuXJZuozvXktJOdkGEN2V4mriUQyCbAMkhK3p6F8FYKo2y6r
 oesVK1SRsETPIf85HZWXCQC8a0CYcrGQrfDgSKUUVCavsJNnnBXGo3fFJFfee46SW6zjGM4jsGF
 IdIOBWHLsvlptDBxW+AEDrALfjYOxS7BUX/mlmiQ8GzF9u2lcXbT7YFx7LVwHLZMv/mjkYxTl2B
 W0Tf15qwJjd3DPxHRMc16h4ZRnb506f40vxB5P0fEPFeVAbAcbt8W8MT//n/L2XZtTiFozbqzA/
 1Dtt+rDWb4e6kKsmEFEZnvO7h9Qfh+fw1piaSEpcdTaDl2L9P29I982DLREA5SXpDTFtlgARUiX
 uJKWDO+0EYw1aho69SRQiNg8FNRhyLF8us+amCPSdWTmdInRcsa4RUfXOSaIAfaHJAK8G/M00k0
 QQNAcWkm+lS9/p/q2jPdCCB8CxqcxGU/h8JspRq6G+vaU3VWsflJcsYXbKBvdY4JMNm156YTByf
 lYnFBgxW6Sf4no7zS36jV/0b6Pr7ieDMpbEnpKnWQ/znUNeXVifX6mSFo5q0FjTARTflKwuwXTN
 tqKF15a122clC0A==
X-Developer-Key: i=wiz28@protonmail.com; a=openpgp;
 fpr=201C0C0D542241C3AB8A0A1951481E2CB03BF45A
X-Endpoint-Received: by B4 Relay for wiz28@protonmail.com/default with auth_id=1862
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The GSBI ACPI method on some IdeaPads reports battery details which the
ACPI battery driver does not show. This series exposes the temperature
and the manufacture date through a power supply extension.

I added a second extension instead of adding variants of the existing
charge_types ones because the two depend on different ACPI methods. I am
happy to change this if you prefer a single extension.

Tested on a Lenovo IdeaPad 3 15ALC6 (82KU) with the pdx86 for-next
branch.

Signed-off-by: Sourajyoti Basak <wiz28@protonmail.com>
---
Sourajyoti Basak (2):
      platform/x86: ideapad-laptop: Add battery temperature reporting
      platform/x86: ideapad-laptop: Add battery manufacture date

 drivers/platform/x86/lenovo/ideapad-laptop.c | 179 +++++++++++++++++++++++++--
 1 file changed, 168 insertions(+), 11 deletions(-)
---
base-commit: 651456dcd86b1c066076ab895490e8557e2dcf9e
change-id: 20261213-ideapad-battery-temp-e77fc51110cd

Best regards,
--  
Sourajyoti Basak <wiz28@protonmail.com>


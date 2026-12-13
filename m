From: Slava Birin <slavabirin1@yandex.ru>
Subject: [PATCH v2 0/2] platform/asus: asus-wmi: Rename PM callbacks and
 restore battery charge threshold
Date: Sun, 13 Dec 2026 17:49:15 +0100
Message-Id: <20261213-asus-wmi-restore-charge-threshold-v2-0-0d87da032862@yandex.ru>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/5WOTQ6CMBBGr0Jm7RhaiYIr72FY9Ge0Y5SaFhBCu
 LstnsDlm7y8bxaIFJginIsFAo0c2XcJ5K4A41R3J2SbGGQpj0KKA6o4RPy8GAPF3gfCpIWk9S4
 dnH9aVNKW2pha2EZD6rwD3XjaNq7tj+OgH2T6HM6G45yatydGkb1/9kaBApuTqjRJVdumusyqs
 zTtwwDtuq5fW+pGK+QAAAA=
X-Change-ID: 20261213-asus-wmi-restore-charge-threshold-a2d0bcc81d9b
To: Corentin Chary <corentin.chary@gmail.com>, 
 "Luke D. Jones" <luke@ljones.dev>, Denis Benato <denis.benato@linux.dev>
Cc: platform-driver-x86@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Slava Birin <slavabirin1@yandex.ru>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797180555; l=1488;
 i=slavabirin1@yandex.ru; s=20261208; h=from:subject:message-id;
 bh=THEE014nAZgpNGoDbe/TkXjvFizltNun8rcQJ395wF8=;
 b=3jFpArm3BNtzdP5qCQGswfglfZDju5eUofRvX7soDz9IEApMgJ9gF1pAwtCc209XDMJIKAmnL
 fN34WmnsejjB6pyN3r+VjJmYWEk6AFLqWYFoIf1q56zHtZZxHf+qZHD
X-Developer-Key: i=slavabirin1@yandex.ru; a=ed25519;
 pk=lCMJTKIqpFN0JekBqI0LyzjdOZEYZxVJ4VIx403ESMA=
X-Endpoint-Received: by B4 Relay for slavabirin1@yandex.ru/20261208 with auth_id=1794
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Rename the legacy asus_hotk_* dev_pm_ops callbacks in asus-wmi to
asus_wmi_* (as they manage power management for the entire driver, not
just hotkeys), and restore the cached battery charge control threshold
(ASUS_WMI_DEVID_RSOC) in asus_wmi_restore() after hibernation.

Signed-off-by: Slava Birin <slavabirin1@yandex.ru>
---
Changes in v2:
- Add patch 1/2 renaming asus_hotk_{thaw,resume,restore,prepare}() to
  asus_wmi_{thaw,resume,restore,prepare}() (suggested by Denis Benato).
- Update patch 2/2 to apply on top of asus_wmi_restore() and clarify in
  the commit message that normal suspend and poweroff retain the
  threshold while hibernation (S4) resets it.
- Link to v1: https://patch.msgid.link/20261213-asus-wmi-restore-charge-threshold-v1-1-97a4be2a8d94@yandex.ru

To: Corentin Chary <corentin.chary@gmail.com>
To: "Luke D. Jones" <luke@ljones.dev>
To: Denis Benato <denis.benato@linux.dev>
Cc: platform-driver-x86@vger.kernel.org
Cc: linux-kernel@vger.kernel.org

---
Slava Birin (2):
      platform/asus: asus-wmi: Rename asus_hotk_* PM callbacks to asus_wmi_*
      platform/asus: asus-wmi: Restore battery charge threshold after hibernation

 drivers/platform/asus/asus-wmi.c | 23 ++++++++++++++---------
 1 file changed, 14 insertions(+), 9 deletions(-)
---
base-commit: efc310878106a5fa976603093814b63d6ac26fb9
change-id: 20261213-asus-wmi-restore-charge-threshold-a2d0bcc81d9b

Best regards,
--  
Slava Birin <slavabirin1@yandex.ru>


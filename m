From: Cryolitia PukNgae <cryolitia.pukngae@linux.dev>
Subject: [PATCH RFC 0/2] Input: add native Unicode character input events
Date: Fri, 11 Dec 2026 13:01:25 +0800
Message-Id: <20261211-input-v1-0-f241b15db982@linux.dev>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWMwQpAQBgGX0Xf2dbuKsVVeQBXOVh+/A5Lu0jJu
 1scZ5rmgifH5JFHFxwd7HmxAVQcoZtaO5LgPjC01KnSSgm2674JIw3JLEmzgSRCuzoa+Pw+Naq
 yQPNLv5uZuu094L4fRsND+m4AAAA=
X-Change-ID: 20261211-input-b0be09369fe0
To: Dmitry Torokhov <dmitry.torokhov@gmail.com>, 
 Jiri Kosina <jikos@kernel.org>, Benjamin Tissoires <bentiss@kernel.org>
Cc: Jonathan Corbet <corbet@lwn.net>, 
 Shuah Khan <skhan@linuxfoundation.org>, 
 Randy Dunlap <rdunlap@infradead.org>, Dexuan Cui <decui@microsoft.com>, 
 Harry Cutts <hcutts@chromium.org>, 
 Peter Hutterer <peter.hutterer@who-t.net>, linux-input@vger.kernel.org, 
 linux-doc@vger.kernel.org, zhanjun@uniontech.com, kernel@uniontech.com, 
 Qingyan Li <soragoto@soragoto.io>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796965287; l=2163;
 i=cryolitia.pukngae@linux.dev; s=20260401; h=from:subject:message-id;
 bh=ZB+df5vzJXPPT/mYHT5v9Y+DscKxiTNUhdRV/GVroX0=;
 b=27W5eUVfzpwdqcMK67T3dvDFEoK+GJJveZL+Dt/vI3ox4w+Dy/aqx4WOltUkTaBSaFRO8oB8q
 ogD2q7z91aICOMpP4ehYHngG+P/kYbCwlOHF4oueJ0mFjix8tzvEP5p
X-Developer-Key: i=cryolitia.pukngae@linux.dev; a=ed25519;
 pk=kF6wBkp7j9167keuk8Q9RvPgMRPuHlJztbLy0vbJ3K0=
X-Endpoint-Received: by B4 Relay for cryolitia.pukngae@linux.dev/20260401 with auth_id=712
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

QMK has UC(0x03b1) for entering a Greek alpha [1]. Its Linux mode
sends Ctrl+Shift+U, the hex digits and Space by default. The keyboard
already knows which character to send, but this requires an input
method that understands the sequence.

HID already defines a Unicode usage page (0x10) [2]. I'd like to get
these character values through evdev. Mapping them to keycodes runs
into the layout problem that came up in the Hyper-V clipboard text
discussion in 2014 [3].

The first patch adds an input-only MSC_UNICODE event. Each event is a
Unicode scalar value, and two events with the same value are two
character submissions. The HID page is limited to UCS-2, but I don't
think the input ABI should be.

For HID, I've only hooked up single-selector absolute arrays in
keyboard and keypad collections with ranges that fit the existing
usage table. A new selection generates a character, holding or
releasing it does not. This doesn't require any HID parser changes.

Does reporting characters at the input layer make sense? If so,
would EV_MSC be the right place for this?

I used OpenAI Codex to help generate the code, documentation and
changelogs for the proposed Unicode event and minimal HID mapping.

[1] https://docs.qmk.fm/features/unicode
[2] https://www.usb.org/sites/default/files/hut1_7.pdf (section 19)
[3] https://lkml.indiana.edu/hypermail/linux/kernel/1408.1/04313.html
    https://lkml.iu.edu/1408.2/00989.html

---
Cryolitia PukNgae (2):
      Input: introduce MSC_UNICODE character events
      HID: report characters from the Unicode usage page

 Documentation/input/event-codes.rst    | 17 +++++++++++
 drivers/hid/hid-debug.c                |  1 +
 drivers/hid/hid-input.c                | 52 ++++++++++++++++++++++++++++++++++
 drivers/input/input.c                  | 10 ++++++-
 include/linux/hid.h                    |  1 +
 include/uapi/linux/input-event-codes.h |  1 +
 6 files changed, 81 insertions(+), 1 deletion(-)
---
base-commit: b3b75d4f18c4fe2f2be3cb718095483d46330808
change-id: 20261211-input-b0be09369fe0

Best regards,
--  
Cryolitia PukNgae <cryolitia.pukngae@linux.dev>


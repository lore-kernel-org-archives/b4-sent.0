From: Cryolitia PukNgae <cryolitia.pukngae@linux.dev>
Subject: [PATCH v2 0/2] Input: add native Unicode character input events
Date: Mon, 21 Dec 2026 14:38:44 +0800
Message-Id: <20261221-input-v2-0-bf0391d6103d@linux.dev>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/12Nyw6CMBBFf4XM2ppOVSKu+A/DwsJUxphC+gqG9
 N+luHN5knPPXcGTY/Jwq1ZwlNjzZDdQhwr68WGfJHjYGJRUNSpEwXaOQWipSTanujEkYXNnR4a
 XvXPvfuyjflEfyrgYI/swuc9+lLB4/82EQgqjzqjxMujmqto327gcB0rQ5Zy/KbSrdqwAAAA=
X-Change-ID: 20261211-input-b0be09369fe0
To: Dmitry Torokhov <dmitry.torokhov@gmail.com>, 
 Jiri Kosina <jikos@kernel.org>, Benjamin Tissoires <bentiss@kernel.org>
Cc: Jonathan Corbet <corbet@lwn.net>, 
 Shuah Khan <skhan@linuxfoundation.org>, 
 Randy Dunlap <rdunlap@infradead.org>, Dexuan Cui <decui@microsoft.com>, 
 Harry Cutts <hcutts@chromium.org>, 
 Peter Hutterer <peter.hutterer@who-t.net>, 
 Qingyan Li <soragoto@soragoto.io>, linux-input@vger.kernel.org, 
 linux-doc@vger.kernel.org, zhanjun@uniontech.com, kernel@uniontech.com, 
 Cryolitia PukNgae <cryolitia.pukngae@linux.dev>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797835132; l=3340;
 i=cryolitia.pukngae@linux.dev; s=20260401; h=from:subject:message-id;
 bh=avQkovFlPdhHPEhmcE/J+RNrq4YHQCPQFx6gdTrkDas=;
 b=hGfU2kN3DPoFUcaLtIOVBvRVBx36m5zzzB3omwLwf00tQuQXX1ESSMfvTrIt9o+50OUoZ9o8J
 pB3jPZs2RY2BZiQA9mcfNswz/YjybzfiRmtwJyn9Fms0qklt79M2t/S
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

Qingyan pointed out that v1 throws away key state that we already have
for HID arrays. With a key on a programmable keyboard mapped to a
Chinese character or a mathematical symbol, it would be useful for
userspace to see both transitions for repeat and modifier handling.
Devices supplying resolved text can send press/release pairs instead.

The first patch now encodes the key state in the low bit of the
MSC_UNICODE value and the Unicode scalar in the remaining bits. The
HID patch passes through both transitions, still only for
single-selector absolute arrays in keyboard and keypad collections.
The HID usage page is limited to UCS-2 but the input ABI need not be.

I haven't added state tracking to the input core. For SYN_DROPPED, my
proposal for now is that userspace forgets which Unicode keys were
held and tolerates unmatched releases. That doesn't recover a key
which is still down, and we don't have the equivalent of the EV_KEY
releases on suspend or inhibition either. Is this sufficient, or
should we track the held keys in the kernel?

I tested the press and release paths, modifier events and the HID
single-entry ranges using uinput and UHID on UML.

I used OpenAI Codex to help generate and revise the code,
documentation and changelogs.

[1] https://docs.qmk.fm/features/unicode
[2] https://www.usb.org/sites/default/files/hut1_7.pdf (section 19)
[3] https://lkml.indiana.edu/hypermail/linux/kernel/1408.1/04313.html
    https://lkml.iu.edu/1408.2/00989.html

---
Changes in v2:
- Report Unicode press/release events instead of character submissions
  (Qingyan Li).
- Allow singleton array ranges and skip surrogate usages (Sashiko).
- Add missing Signed-off-by and Suggested-by tags.
- Link to v1: https://patch.msgid.link/20261211-input-v1-0-f241b15db982@linux.dev

To: Dmitry Torokhov <dmitry.torokhov@gmail.com>
To: Jonathan Corbet <corbet@lwn.net>
To: Shuah Khan <skhan@linuxfoundation.org>
To: Randy Dunlap <rdunlap@infradead.org>
To: Jiri Kosina <jikos@kernel.org>
To: Benjamin Tissoires <bentiss@kernel.org>
Cc: linux-input@vger.kernel.org
Cc: linux-doc@vger.kernel.org

---
Cryolitia PukNgae (2):
      Input: introduce MSC_UNICODE character key events
      HID: report key events from the Unicode usage page

 Documentation/input/event-codes.rst    | 25 ++++++++++++++++
 drivers/hid/hid-debug.c                |  1 +
 drivers/hid/hid-input.c                | 53 ++++++++++++++++++++++++++++++++++
 drivers/input/input.c                  | 12 +++++++-
 include/linux/hid.h                    |  1 +
 include/uapi/linux/input-event-codes.h |  1 +
 6 files changed, 92 insertions(+), 1 deletion(-)
---
base-commit: b3b75d4f18c4fe2f2be3cb718095483d46330808
change-id: 20261211-input-b0be09369fe0

Best regards,
--  
Cryolitia PukNgae <cryolitia.pukngae@linux.dev>


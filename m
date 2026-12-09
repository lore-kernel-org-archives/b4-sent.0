From: =?utf-8?q?Beno=C3=AEt_Perrin?= <benoit.perrin@m4x.org>
Subject: [PATCH BlueZ 0/2] audio: Fix A2DP service stuck connecting after
 Open collision
Date: Wed, 09 Dec 2026 13:09:23 +0100
Message-Id: <20261209-a2dp-open-collision-v1-0-20d53f68519e@m4x.org>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDIwNL3USjlALd/ILUPN3k/JwcsHpdE3Mjc/M0Y6OUZNM0JaDOgqLUtMw
 KsKnRSk45palRSrG1tQC+9/B8bAAAAA==
X-Change-ID: 20261209-a2dp-open-collision-47277f32dc5f
To: Linux Bluetooth <linux-bluetooth@vger.kernel.org>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796818355; l=1441;
 i=benoit.perrin@m4x.org; s=20261209; h=from:subject:message-id;
 bh=XsCcf1enLpNevVC4ExZ6wFnZP4a0fK4LelQ9d5tkKFk=;
 b=Ma8Aa6m/JE5zAinutSUaG2dnNPFCjELwuCCR25uAMNTeXE9TsUMozSJKGiVxbVmH77ZWwhwvw
 xJVedExRtbBCotanEP8cIZozf97NRX6wVLZbZF9qrmdTCjfBGmurOb7
X-Developer-Key: i=benoit.perrin@m4x.org; a=ed25519;
 pk=HULaTzCz1QTCbYwWJQ2w9pdGDSb2y5p16zHkLPREngU=
X-Endpoint-Received: by B4 Relay for benoit.perrin@m4x.org/20261209 with auth_id=1811
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Hi,

On BlueZ 5.85, bluetoothd ended up rejecting every Device1.Connect() to
a headset with br-connection-busy, until Device1.Disconnect() was
called. Its log points to an AVDTP Open collision, both sides sending an
Open for the same stream: the analysis is in
https://github.com/bluez/bluez/issues/2989.

Patch 1 completes the a2dp-sink or a2dp-source service when its stream
goes back to idle while it is still connecting. Patch 2 adds a
functional test, with a scripted sink sending the colliding Open: it
fails without patch 1.

Tested with the A2DP and AVRCP tests of test/functional, on x86_64 with
KVM.

I also ran patch 1 on top of 5.85 (Ubuntu 26.04) with the headset, a
Sony WF-1000XM6: 17 connections went fine, 11 of them with playback and
a switch to HFP and back, and one initiated by the headset. The
collision did not happen again, so only the test exercises the new
path.

Regards,
Benoît

---
Benoît Perrin (2):
      audio: Fix service stuck connecting when stream is released
      test: Cover A2DP Open collision

 doc/functional-a2dp.rst      |  36 ++++++++
 profiles/audio/sink.c        |   7 ++
 profiles/audio/source.c      |   7 ++
 test/functional/test_a2dp.py | 201 ++++++++++++++++++++++++++++++++++++++++++-
 4 files changed, 249 insertions(+), 2 deletions(-)
---
base-commit: 8ac90df0cd920f04b80e8457715fad73e1d872e1
change-id: 20261209-a2dp-open-collision-47277f32dc5f


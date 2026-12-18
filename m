From: Samuel Herdman <lk.gzpc0@passmail.com>
Subject: [PATCH BlueZ 0/3] Skip client features on broken devices
Date: Fri, 18 Dec 2026 22:54:13 +1100
Message-Id: <20261218-client-features-v1-v1-0-0d4348f4151c@passmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAOUeJWsC/yWMwQrCMBAFf6Xs2YUmSpEe/QzFQxNf7EqJkk1Ko
 fTfG/U4AzMrKZJAqW9WSphF5R0rmENDfhziEyyPymRb2xlrzuwnQcwcMOSSoDwbhu1wcnDH0Aa
 q4SchyPKb3ugyFVzp/tda3As+f4e0bTtsogZTfQAAAA==
X-Change-ID: 20261218-client-features-v1-e26e4beb3f0f
To: linux-bluetooth@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797594873; l=1572;
 i=lk.gzpc0@passmail.com; s=linux-kernel-email; h=from:subject:message-id;
 bh=R2Tx1OkpB4y4mymCRNKGJS6Mkpidej/Qo3D0dwU2rYg=;
 b=cDo05n4NpW1DKyG062OsJ+25AueW40tPx3zk4KriTFKOrAaNjvks1zXiVZovZFLBtll7mtiGj
 YKG9DiRXNq6C/9/ZsLT6iAIYqtgZoz0eNnu+VVWQVzrh/7URNMtTZCu
X-Developer-Key: i=lk.gzpc0@passmail.com; a=ed25519;
 pk=tqivbAq+N5SMZTlmU8VfcD5yzezM4r5J8zXeFSl+KIE=
X-Endpoint-Received: by B4 Relay for lk.gzpc0@passmail.com/linux-kernel-email with auth_id=1519
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The Sony ULT FIELD 1 stops responding when Client Supported Features is
written over BR/EDR, so it has no audio when it reconnects. The same was
reported for the Marshall Motif II A.N.C. in issue #2800.

This skips the write for these two devices only.

Tested with a Sony ULT FIELD 1, firmware 3400:

- Unmodified 5.86: the write was sent on 3 of 4 connections. Nothing was
  received from the speaker more than 25 ms after it, and the link was
  lost to the supervision timeout 20 s later. The connection without
  the write streamed audio normally.
- With these changes: 4 of 4 reconnections on master and 6 of 6 on 5.86
  streamed audio. The speaker opened an ATT channel each time and there
  was no write.

The Marshall entry is based on the report and has not been tested.

Link: https://github.com/bluez/bluez/issues/2800
Link: https://github.com/bluez/bluez/issues/1092
Assisted-by: Claude:claude-opus-5-5
---
Samuel Herdman (3):
      shared/gatt-client: Add skip features function
      unit/test-gatt: Add test for skipping features
      device: Skip client features on broken devices

 src/device.c             | 45 ++++++++++++++++++++++++++++++++++++++
 src/shared/gatt-client.c | 16 ++++++++++++++
 src/shared/gatt-client.h |  1 +
 unit/test-gatt.c         | 56 ++++++++++++++++++++++++++++++++++++++++++++++++
 4 files changed, 118 insertions(+)
---
base-commit: ed0f6f1b91746de0755123c7906073b9b8a0761f
change-id: 20261218-client-features-v1-e26e4beb3f0f

Best regards,
--  
Samuel Herdman <lk.gzpc0@passmail.com>


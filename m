From: Maoyi Xie <maoyixie.tju@gmail.com>
Subject: [PATCH v3 0/2] HID: intel-ish-hid: Size the buffers for a later,
 larger response
Date: Sun, 06 Dec 2026 00:07:02 +0800
Message-Id: <20261206-ishtp-hid-buffers-v3-0-1dff00637cb7@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAKc2FGsC/yWMSw7CMAwFr1J5jaU2QBS4CmKRj0PMIq3iFFWqe
 ncSWM7Tm9lBqDAJ3IcdCn1YeM4NzqcBfLL5RcihMahR6UmNV2RJdcHEAd0aIxVBo024XazTZCZ
 o3lIo8vZrPp5/ltW9ydce6g9nhdAVm33qU4/FuWCmrcJxfAEOQK+dlAAAAA==
X-Change-ID: 20261205-ishtp-hid-buffers-868d94ab6e81
To: Jiri Kosina <jikos@kernel.org>, 
 Srinivas Pandruvada <srinivas.pandruvada@linux.intel.com>
Cc: Maoyi Xie <maoyixie.tju@gmail.com>, linux-input@vger.kernel.org, 
 Benjamin Tissoires <bentiss@kernel.org>, Zhang Lixu <lixu.zhang@intel.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796486823; l=1437;
 i=maoyixie.tju@gmail.com; s=20261205; h=from:subject:message-id;
 bh=C8dVmQxPQCLlNr3nylp7hQvxhI8bl/w1HEta6vjYMc4=;
 b=iDB8icr87+HkxSKQUYPbwRUJbbOMe0nZgH6yVSGwGT2X0N0nS5krOUoTT1gamZ0lAk6O9pnCM
 w3HkipMXWCBDKQ1wTbiSadkh0Atr86IP7bazFQ4MsKkVnoG50z49Z8I
X-Developer-Key: i=maoyixie.tju@gmail.com; a=ed25519;
 pk=ydzJ0f1uQvj5L6EhJ06HNQgqdJc9AbK3VpVFt+TW8R8=
X-Endpoint-Received: by B4 Relay for maoyixie.tju@gmail.com/20261205 with auth_id=1755
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Both patches fix buffers in process_recv() that are allocated for the
first firmware response and then reused for later, larger ones.

Patch 2 now allocates MAX_HID_DEVICES entries. A count above
MAX_HID_DEVICES is left to the pending patch [1].

The series is now based on hid.git for-next. On for-7.4/upstream-fixes,
patch 2 conflicts with the older devm_kcalloc() call. I can send a
version for that branch if you prefer.

I used an LLM to help write the harness and these patches.

Changes in v3:
- Patch 1 is unchanged except for the tags from Zhang Lixu and
  Srinivas Pandruvada.
- Patch 2 uses MAX_HID_DEVICES instead of U8_MAX, as Zhang Lixu
  suggested.

v2: https://lore.kernel.org/linux-input/20261125090633.1385386-1-maoyixie.tju@gmail.com/
v1: https://lore.kernel.org/linux-input/20261123092816.2200718-1-maoyixie.tju@gmail.com/

[1] https://lore.kernel.org/all/tencent_130404E5ABECE66E8D0E70D8E6892C751C0A@qq.com/

---
Maoyi Xie (2):
      HID: intel-ish-hid: Reallocate the descriptor buffers for a longer response
      HID: intel-ish-hid: Allocate hid_devices for MAX_HID_DEVICES entries

 drivers/hid/intel-ish-hid/ishtp-hid-client.c | 27 ++++++++++++++++-----------
 1 file changed, 16 insertions(+), 11 deletions(-)
---
base-commit: 47d0d5ce3cfca63a04eabcbeef7086d06240ff97
change-id: 20261205-ishtp-hid-buffers-868d94ab6e81

Best regards,
-- 
Maoyi Xie <maoyixie.tju@gmail.com>


From: Joe <joe@sudmix.de>
Subject: [PATCH v2 0/6] Ask again for a changed WPA3 password
Date: Sun, 13 Dec 2026 15:50:51 +0100
Message-Id: <20261213-sae-ask-again-v2-v2-0-0867ff984377@sudmix.de>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/32NQQ7CMAwEv1L5jFESNT1w4h+oBytxWwuRohiio
 ip/J/QBHGe1O7uDchZWuHQ7ZC6isqYG7tRBWCjNjBIbgzNusM46VGIkvSPNJAmLw8ADRR+M9z1
 Bmz0zT7IdytvYeBF9rflzPBT7S//IikWDxgbqA02tZK76jg/ZzpFhrLV+AbHu/HOwAAAA
X-Change-ID: 20261212-sae-ask-again-v2-ce6ad5c0554a
To: iwd@lists.linux.dev
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797173485; l=2909;
 i=joe@sudmix.de; s=default; h=from:subject:message-id;
 bh=gw+N0HnnJL52uRe+NNa506Ih3ix78ZXyS99GOtJxwtI=;
 b=2rFesNThj/PSD+LKDkoru/HH4EJNrOaUibxKuvoHUNsj8z0yzkOyYgc7UodyRlfpcme6usEXe
 VEGqGlHD0oGBJZ2sFilBxTw5HGsXSKw9mMCowaVsnVrHs2ihVLxdFPm
X-Developer-Key: i=joe@sudmix.de; a=ed25519;
 pk=vaX11uVm57me/1N8otNmzMMnsE+f0U3/Hi9TCPbnvZM=
X-Endpoint-Received: by B4 Relay for joe@sudmix.de/default with auth_id=1151
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When the password of a known WPA3 network is changed on the AP, iwd
keeps connecting with the saved passphrase and never asks the agent
for the new one, unlike for WPA2-PSK. The only way to enter the new
password is to forget the network first.

Patches 1 and 2 make SAE return -ENOKEY for the two ways a wrong
password shows: the AP rejects our Confirm (Challenge Failure, or
Unspecified Failure with sae_track_password), or the AP's own Confirm
does not verify. The latter is what a station sees from an AP that
sends its Confirm without waiting for ours: mac80211 then considers
the authentication done and drops the AP's rejection of our Confirm.
Patch 3 reports -ENOKEY as a handshake failure, so that station asks
for the passphrase on the next Connect(). Patch 4 checks the new
return values in unit/test-sae, patches 5 and 6 add autotests for both
cases.

Tested under UML (Linux 7.3-rc6) with hostapd 2.12.2. The unit tests
fail with the old sae.c, the first autotest fails without patches 1
and 3, the second without patch 2. testSAE otherwise gives
the same results with and without it; four tests fail here either way
(autoconnect_test H2E and H2E_password_identifier, connection_test
H2E_Group20, timeout_test sta_confirm_not_acked). To run on this
kernel, tools/hwsim needed a local change, as it refuses radios with
more than two addresses in sysfs, and tools/run-tests one for Python
3.14, which defaults to forkserver.

---
Changes in v2:
- Also treat an AP's Confirm that does not verify as a wrong password
  (new patch 2), with an autotest (patch 6)
- netdev: one patch with the final logic; deauthenticate when the
  kernel considers the authentication done; reason code, not status
- Commit messages: hostapd's status codes, what mac80211 does, and
  what a forged frame can do now
- unit: check the new return values
- Link to v1: https://lore.kernel.org/r/20261212-sae-ask-again-v2-v1-0-01ca4caf2610@sudmix.de

---
Joe (6):
      sae: treat Challenge Failure on Confirm as -ENOKEY
      sae: treat an unverified AP Confirm as -ENOKEY
      netdev: handle SAE -ENOKEY as a handshake failure
      unit: check SAE results for a wrong password
      auto-t: add SAE test for a changed password
      auto-t: test SAE password change, early Confirm

 autotests/testSAE/password_changed_test.py     | 80 ++++++++++++++++++++++++++
 autotests/testSAE/profiles/ssidSAE.psk.changed |  2 +
 autotests/testSAE/ssidSAE.conf                 |  1 +
 src/netdev.c                                   | 20 +++++++
 src/sae.c                                      | 21 ++++++-
 unit/test-sae.c                                | 44 +++++++++++++-
 6 files changed, 163 insertions(+), 5 deletions(-)
---
base-commit: d003d0e593323b3de427f01284ede81ba61e9dcc
change-id: 20261212-sae-ask-again-v2-ce6ad5c0554a

Best regards,
-- 
Joe <joe@sudmix.de>


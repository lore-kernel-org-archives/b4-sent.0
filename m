From: Dickson Wu <dickson.wu@certik.com>
Subject: [PATCH 6.1.y 0/2] Two security fixes for 6.1.y
Date: Fri, 11 Dec 2026 06:07:29 +0000
Message-Id: <20261211-btrfs-tipc-61b-v1-0-e04d65f24c25@certik.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIACGTG2sC/1WNSw7CMAxEr1J5jQsOEFVcBbHIx6FBKK3igEBV7
 04CK5bzNPNmAeEcWeDULZD5GSVOqQbadOBGk66M0dcMaqc0KSK0JQfBEmeHmiwqM/jhcAxhzwR
 1NGcO8fUVnkH31L/h8sPysDd2pcla0RphtNkkNzYknHyZpjs2vv0/gXX9AAn+MI2oAAAA
X-Change-ID: 20261211-btrfs-tipc-61b-2a8d845ff3e1
To: stable@vger.kernel.org
Cc: FAN YE <fy15309206903@gmail.com>, David Sterba <dsterba@suse.com>, 
 Qu Wenruo <wqu@suse.com>, linux-btrfs@vger.kernel.org, 
 David Laight <david.laight.linux@gmail.com>, 
 Jakub Kicinski <kuba@kernel.org>, Jon Maloy <jmaloy@redhat.com>, 
 netdev@vger.kernel.org, tipc-discussion@lists.sourceforge.net
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796969249; l=1052;
 i=dickson.wu@certik.com; s=dickson-b4; h=from:subject:message-id;
 bh=cXYcuaWWTzxOBT5W7RW2PRvGZSYweNB7jX6muwUZkdU=;
 b=fLzXPhDvTkD8k9hN2rBFkxsaOFLlJOESFPKcShzTa18Z5P11akA5ycXZSAKO8urhv4Fu3C0sE
 XxQjwokSwg4Ab6rXlhd6+N91/Au4LDuEOHHleVmAGAJbcejvWhMIqka
X-Developer-Key: i=dickson.wu@certik.com; a=ed25519;
 pk=fxH7FS4FdojeJSGLJzgKdfO51Rvr4EW30yinj2mc1vg=
X-Endpoint-Received: by B4 Relay for dickson.wu@certik.com/dickson-b4 with auth_id=1647
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Two fixes that 6.6.y, 6.12.y and 6.18.y already have. Each patch
notes what differs in this branch and what was tested.

1. btrfs: zstd: fix lost wakeup when waiting for a workspace
   (CVE-2026-98079), adapted to the global zstd workspace manager
   used by 6.1.y.
2. tipc: Dont send random pad bytes in RESET/ACTIVATE messages
   (CVE-2026-98097), adapted to the three-argument strscpy().

Both were tested on v6.1.194.

The backport and the test runs were prepared with AI coding tools
(OpenAI Codex agents, with review by Claude). I went over the result
before signing off.

---
David Laight (1):
      tipc: Dont send random pad bytes in RESET/ACTIVATE messages

FAN YE (1):
      btrfs: zstd: fix lost wakeup when waiting for a workspace

 fs/btrfs/zstd.c | 11 ++++++++++-
 net/tipc/link.c |  6 +++---
 2 files changed, 13 insertions(+), 4 deletions(-)
---
base-commit: 4560fa720c48d7341a248bbd0d722db71ba6b421
change-id: 20261211-btrfs-tipc-61b-2a8d845ff3e1

Best regards,
--  
Dickson Wu <dickson.wu@certik.com>


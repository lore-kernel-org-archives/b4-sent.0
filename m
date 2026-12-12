From: Dickson Wu <dickson.wu@certik.com>
Subject: [PATCH 6.12.y 0/3] Three wireless fixes for 6.12.y
Date: Sat, 12 Dec 2026 02:06:01 +0000
Message-Id: <20261212-wifi-612-v1-0-25650eef67bf@certik.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAmsHGsC/zWMSw7CMAwFr1J5jUvjRQhcBbFIUpcaoRTF5aeqd
 ycBsXtvNJoFlLOwwqFZIPNDVKZUjtk0EEefzozSlw/UkTVkCJ8yCJaJ1nE05Dq/c3so+i3zIK9
 v6gi2NdS+4fTjeg8XjnPtVDN4ZQzZpzhWpJz6eZquWPn234d1/QBiQg24nQAAAA==
X-Change-ID: 20261212-wifi-612-68ec1280a789
To: stable@vger.kernel.org
Cc: Johannes Berg <johannes.berg@intel.com>, 
 Yuchao Zhang <ndaugoing@gmail.com>, linux-wireless@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797041161; l=1620;
 i=dickson.wu@certik.com; s=dickson-b4; h=from:subject:message-id;
 bh=XjBJXslwCB7T5sUYmrj7t3EHGayr7hJfdDbiMV139/Y=;
 b=cB71Ga6qw+gx4dxeGfyjB9/U3MoLVf948Hi0VUBCJjxzOF/FVjMS/ir1mNqH1BcGU35Ov34pc
 cWZ79F0gilhCm50Sor+U0+x2pKd83VZZf1IOxITZ+1SrBQZa78GG+FP
X-Developer-Key: i=dickson.wu@certik.com; a=ed25519;
 pk=fxH7FS4FdojeJSGLJzgKdfO51Rvr4EW30yinj2mc1vg=
X-Endpoint-Received: by B4 Relay for dickson.wu@certik.com/dickson-b4 with auth_id=1647
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

These fix CVE-2026-98829 and CVE-2026-98424. Patch 1 drops a reassembled
fragment chain whose total length would overflow extra_len. Patches 2
and 3 undo a wiphy network namespace switch when renaming fails, and
move a wiphy out of a dying namespace even if one of its interfaces
can't follow.

Tested on v6.12.121: allmodconfig W=1 builds of net/mac80211/rx.o and
net/wireless/core.o, base vs patched, no new warnings. Both kernels
boot under QEMU/KVM with mac80211_hwsim, register phy0 and phy1, and
pass the cfg80211 KUnit suites. The overflow and the rename and
namespace-exit failure paths were reviewed in the source only; they
were not triggered at runtime.

The backport and the test runs were prepared with AI coding tools
(OpenAI Codex agents, with review by Claude). I went over the result
before signing off.

The backport and the test runs were prepared with AI coding tools
(OpenAI Codex agents, with review by Claude). I went over the result
before signing off.

---
Johannes Berg (2):
      wifi: cfg80211: undo netns switch if renaming the wiphy fails
      wifi: cfg80211: get the wiphy out of a dying network namespace

Yuchao Zhang (1):
      wifi: mac80211: drop oversized fragments to avoid extra_len overflow

 net/mac80211/drop.h |   1 +
 net/mac80211/rx.c   |   6 +++
 net/wireless/core.c | 115 ++++++++++++++++++++++++++++++++--------------------
 3 files changed, 77 insertions(+), 45 deletions(-)
---
base-commit: 9d1a0a88d90ae4f45ec1a123b0a20ffd35ae54e4
change-id: 20261212-wifi-612-68ec1280a789

Best regards,
--  
Dickson Wu <dickson.wu@certik.com>


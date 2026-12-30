From: Maoyi Xie <maoyixie.tju@gmail.com>
Subject: [PATCH iwlwifi-next 0/2] wifi: iwlwifi: fw: avoid u32 overflow in
 the RXF and TXF dump sizes
Date: Wed, 30 Dec 2026 16:35:14 +0800
Message-Id: <20261230-iwlwifi-fw-dump-size-overflow-v1-0-d664d52b117e@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAELCNGsC/32NwQ6CMBBEf4Xs2U1KNQj+ivHQlq2swUJaoETCv
 9tqvHqcmTczGwTyTAEuxQaeFg48uCTKQwGmU+5OyG3SIIWsSikb5NhHtow2Yjs/Rwz8IhwW8rY
 fIqqTEXUtmmNlzpA2Rk+W18/+FX5VR+sEt28aZv0gM+WLzGsVCLVXznTZ+n+WYdj3N9KXW/PEA
 AAA
X-Change-ID: 20261229-iwlwifi-fw-dump-size-overflow-a4c0880936c7
To: Miri Korenblit <miriam.rachel.korenblit@intel.com>
Cc: Maoyi Xie <maoyixie.tju@gmail.com>, linux-wireless@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798619714; l=997;
 i=maoyixie.tju@gmail.com; s=20261205; h=from:subject:message-id;
 bh=Lsj9c/VuVKiPct11pe+o/UJJA1zvBrxCuiM+cZL71UE=;
 b=OCvSNFIzXsNo9JOQNqwf09yannS/ah+edYKb/09O4dXjpaTNO8ajIoi6pA5RO3NcptpKRq86T
 I/gnbm87N9LBy2mSfqSIz8p+i3jyLtHR1MOijd89R8IrBjAHAK38nlE
X-Developer-Key: i=maoyixie.tju@gmail.com; a=ed25519;
 pk=ydzJ0f1uQvj5L6EhJ06HNQgqdJc9AbK3VpVFt+TW8R8=
X-Endpoint-Received: by B4 Relay for maoyixie.tju@gmail.com/20261205 with auth_id=1755
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The RXF and TXF get_size handlers of the ini dump add FIFO sizes from
the firmware in u32 without an overflow check. A wrapped sum leaves the
dump buffer too small.

Patch 1 fixes a bug found with a CodeQL-based static analysis tool that
we are developing. I noticed the bug in patch 2 during an LLM-assisted
review of patch 1. Each case was reproduced in a userspace harness
under AddressSanitizer. Not tested on hardware. Compile-tested with W=1
on iwlwifi-next.

I used an LLM to help write the harnesses and these patches.

---
Maoyi Xie (2):
      wifi: iwlwifi: fw: avoid u32 overflow in the RXF dump size
      wifi: iwlwifi: fw: avoid u32 overflow in the TXF dump size

 drivers/net/wireless/intel/iwlwifi/fw/dbg.c | 17 ++++++++++++-----
 1 file changed, 12 insertions(+), 5 deletions(-)
---
base-commit: 8872f939d959cba371d634e1e153f5f75bc48a25
change-id: 20261229-iwlwifi-fw-dump-size-overflow-a4c0880936c7

Best regards,
-- 
Maoyi Xie <maoyixie.tju@gmail.com>


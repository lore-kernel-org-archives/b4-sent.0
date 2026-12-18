From: Ahmed Abdelfattah <me@ahmedabdelfattah.dev>
Date: Fri, 18 Dec 2026 16:47:24 +0200
Subject: [PATCH v2] KVM: x86: Document that MSR_IA32_TSC_DEADLINE can't
 always be filtered
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261218-kvm-msr-filter-fastpath-v2-1-c57d1ac0b7d1@ahmedabdelfattah.dev>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/3WNzQ6CMBCEX4Xs2TW0Kogn38Nw2NLFVuUnbW00h
 He3YDx6mnzJzHwTeHaWPZyyCRxH6+3QJ5CbDBpD/ZXR6sQgc1kIKQq8xw4777C1j8ApyIeRgsF
 GyYr1oah4x5DWo+PWvtbnS/1l/1Q3bsJytzSM9WFw71UdxdL7Wcq/ligwx1yVgsSR5L5SZzIda
 1KaHy2FQGarOUI9z/MHAYZvRdsAAAA=
X-Change-ID: 20261216-kvm-msr-filter-fastpath-cb29ed569e3e
To: Sean Christopherson <seanjc@google.com>, 
 Paolo Bonzini <pbonzini@redhat.com>
Cc: Alexander Graf <graf@amazon.com>, kvm@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Ahmed Abdelfattah <me@ahmedabdelfattah.dev>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797605245; l=2162;
 i=me@ahmedabdelfattah.dev; s=20261106; h=from:subject:message-id;
 bh=bQPRJwFriC/4aZShShK/LSiDDYfGiR/H4ZCjTi/iLeA=;
 b=Detbwb1YL1BYeY76DtgT8tI1FuC0i2r/o65Z2pELTRAjY+YuR/hkjaBRKwm1lm4j0ieUth+pY
 XLMnunBJ1+hBfR+7sQMFgNDASF3mwsbEsSmNu+iFlo9UWnWl6k2wds+
X-Developer-Key: i=me@ahmedabdelfattah.dev; a=ed25519;
 pk=DHEHKU4PddrkJ/iYMZpwyyXsFyIQ6ySjTttKLrt9YqI=
X-Endpoint-Received: by B4 Relay for me@ahmedabdelfattah.dev/20261106 with auth_id=1438
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

KVM handles guest writes to MSR_IA32_TSC_DEADLINE in the WRMSR fastpath
without consulting the userspace MSR filter, so a filter that denies
writes to the MSR is honored only when the write takes the full WRMSR
path, e.g. when it comes from L2 or is emulated.

Rather than add a filter lookup to the fastpath, document that filtering
MSR_IA32_TSC_DEADLINE is unsupported when the local APIC is emulated
in-kernel and TSC deadline mode is advertised to the guest, next to the
existing note for x2APIC MSRs.  In that configuration the timer is
emulated by KVM, and userspace that doesn't want the guest to use it
can leave TSC deadline mode out of the guest's CPUID.

Suggested-by: Sean Christopherson <seanjc@google.com>
Link: https://lore.kernel.org/all/ayPosHeWqK0erOzy@seanjc-mac.roam.internal
Signed-off-by: Ahmed Abdelfattah <me@ahmedabdelfattah.dev>
---
Changes in v2:
- Drop the fastpath change and its selftest, and document the
  restriction instead, as suggested by Sean.
- Link to v1: https://patch.msgid.link/20261217-kvm-msr-filter-fastpath-v1-0-0b71a18a249b@ahmedabdelfattah.dev
---
 Documentation/virt/kvm/api.rst | 4 ++++
 1 file changed, 4 insertions(+)

diff --git a/Documentation/virt/kvm/api.rst b/Documentation/virt/kvm/api.rst
index 03d5e1241196..f454033badda 100644
--- a/Documentation/virt/kvm/api.rst
+++ b/Documentation/virt/kvm/api.rst
@@ -4355,6 +4355,10 @@ an error.
    x2APIC MSR accesses cannot be filtered (KVM silently ignores filters that
    cover any x2APIC MSRs).
 
+   MSR_IA32_TSC_DEADLINE accesses cannot be filtered if the local APIC is
+   emulated in-kernel and TSC deadline mode is advertised to the guest (KVM
+   may or may not honor such filters).
+
 Note, invoking this ioctl while a vCPU is running is inherently racy.  However,
 KVM does guarantee that vCPUs will see either the previous filter or the new
 filter, e.g. MSRs with identical settings in both the old and new filter will

---
base-commit: f03e9a4f0579f53cb258933107a4788bc67c98b5
change-id: 20261216-kvm-msr-filter-fastpath-cb29ed569e3e

Best regards,
--  
Ahmed Abdelfattah <me@ahmedabdelfattah.dev>


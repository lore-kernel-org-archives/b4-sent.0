From: Ahmed Abdelfattah <me@ahmedabdelfattah.dev>
Date: Fri, 18 Dec 2026 23:00:05 +0200
Subject: [PATCH v3 3/3] KVM: x86: Document that MSR_IA32_TSC_DEADLINE can't
 always be filtered
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261218-kvm-msr-filter-fastpath-v3-3-6ad3cd764325@ahmedabdelfattah.dev>
References: <20261218-kvm-msr-filter-fastpath-v3-0-6ad3cd764325@ahmedabdelfattah.dev>
In-Reply-To: <20261218-kvm-msr-filter-fastpath-v3-0-6ad3cd764325@ahmedabdelfattah.dev>
To: Sean Christopherson <seanjc@google.com>, 
 Paolo Bonzini <pbonzini@redhat.com>
Cc: Alexander Graf <graf@amazon.com>, kvm@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Ahmed Abdelfattah <me@ahmedabdelfattah.dev>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797627604; l=1753;
 i=me@ahmedabdelfattah.dev; s=20261106; h=from:subject:message-id;
 bh=vrm9XTt1XAfhRbNrdtniHv5uIZQbYMzeD1RcH96CqxM=;
 b=AUnVRI5mUBBUdtSN3AnzJPbrN+SS0+Z7eA4i3sjTKs2Pp/OIoUa0PCm6RB4RoAS+WmPlcwLka
 j4ExX4Hnh27AofQs73JJWyvPQ/2pGTMbLQ35EFr2M5q7atkbNUqKYMx
X-Developer-Key: i=me@ahmedabdelfattah.dev; a=ed25519;
 pk=DHEHKU4PddrkJ/iYMZpwyyXsFyIQ6ySjTttKLrt9YqI=
X-Endpoint-Received: by B4 Relay for me@ahmedabdelfattah.dev/20261106 with auth_id=1438
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

If the local APIC is emulated in-kernel and TSC deadline mode is
advertised to the guest, KVM handles guest writes to
MSR_IA32_TSC_DEADLINE in the WRMSR fastpath without consulting the
userspace MSR filter, so a filter that denies writes to the MSR is
honored only when the write takes the full WRMSR path, e.g. when it
comes from L2 or is emulated.

Rather than add a filter lookup to the fastpath, document that filtering
MSR_IA32_TSC_DEADLINE is unsupported in that configuration, next to the
existing note for x2APIC MSRs.  The timer is emulated by KVM there, and
userspace that doesn't want the guest to use it can leave TSC deadline
mode out of the guest's CPUID.

Suggested-by: Sean Christopherson <seanjc@google.com>
Link: https://lore.kernel.org/all/ayPosHeWqK0erOzy@seanjc-mac.roam.internal
Signed-off-by: Ahmed Abdelfattah <me@ahmedabdelfattah.dev>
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

-- 
2.55.0


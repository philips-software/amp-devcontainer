Feature: Security
  # @sbdl-begin
    security is aspect {
      custom:title is "[@-LINE]"
      description is
      "As a security engineer and security conscious developer,
       to have control over the security posture of my development environment,
       I want to have controls in place to identify and mitigate supply-chain vulnerabilities."
    }

    using { aspect is security }
  # @sbdl-end

  Rule: Build provenance
    # @sbdl-begin
      req-sec-0001 is requirement {
        custom:title is "[@-LINE]"
        description is
        "amp-devcontainer *SHALL* include build provenance as specified in
        [SLSA v1.0 Build L3](https://slsa.dev/spec/v1.0/levels)."
        remark is
        "Including provenance gives confidence that the container images haven't been tampered with
         and can be securely traced back to its source code. The primary purpose is to enable
         [verification](https://slsa.dev/spec/v1.0/verifying-artifacts) that the container image was
         built as expected. Consumers have some way of knowing what the expected provenance should
         look like for a given container image and then compare each container image's actual
         provenance to those expectations. Doing so prevents several classes of [supply chain
         threats](https://slsa.dev/spec/v1.0/threats)."
        custom:verification-type is "CI Verification Gate"
        custom:verification-rationale is
        "The release workflow verifies the signed provenance attestation for the exact image digest
         and checks that its source revision and builder identity match the workflow run. This gate
         verifies the published provenance binding; it does not by itself claim every SLSA Build L3
         criterion has been independently assessed."
      }
    # @sbdl-end

  Rule: Signing
    # @sbdl-begin
      req-sec-0002 is requirement {
        custom:title is "[@-LINE]"
        description is
        "amp-devcontainer *SHALL* cryptographically sign its released container images."
        remark is
        "Cryptographically signing released container images provides integrity and authenticity
         guarantees. It enables consumers to verify that the container image hasn't been tampered
         with and that it indeed originates from the expected publisher. This helps mitigate several
         classes of [supply chain threats](https://slsa.dev/spec/v1.0/threats)."
        custom:verification-type is "CI Verification Gate"
        custom:verification-rationale is
        "Cryptographic signing of released container images is verified through successful
         verification of the image signature using the public identity of the publisher. This is
         separate from verifying the signed provenance attestation.

         Successful verification of the signature provides objective
         evidence that the container image has not been tampered with and that it indeed originates
         from the expected publisher."
      }
    # @sbdl-end

  Rule: Software Bill of Materials (SBOM)
    # @sbdl-begin
      req-sec-0003 is requirement {
        custom:title is "[@-LINE]"
        description is
        "amp-devcontainer *SHOULD* provide a Software Bill of Materials (SBOM) for its released
        container images."
        remark is
        "Providing a Software Bill of Materials (SBOM) enables consumers to identify and manage
         security risks associated with the software components included in the container images. It
         helps identify known vulnerabilities, license compliance issues, and potential supply
         chain risks."
      }
    # @sbdl-end

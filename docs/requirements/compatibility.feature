Feature: Compatibility
  # @sbdl-begin
    compatibility is aspect {
      custom:title is "[@-LINE]"
      description is
      "As a software craftsperson,
       to ensure that my development environment works well with a variety of tools and systems,
       I want my development environment to be compatible with commonly used tools and systems."
    }

    using { aspect is compatibility }
  # @sbdl-end

  Rule: Open Container Initiative (OCI) Image Specification
    # @sbdl-begin
      req-compat-0001 is requirement {
        custom:title is "[@-LINE]"
        description is
        "amp-devcontainer images *SHALL* be compatible with the
         [OCI image specification](https://github.com/opencontainers/image-spec/blob/main/spec.md)"
        remark is
        "Compatibility with the OCI Image Specification promotes interoperability
         across container runtimes and tooling."
        custom:verification-type is "CI Verification Gate"
        custom:verification-rationale is
        "OCI compatibility is verified through successful consumption and
         execution of released images using multiple independent OCI-compatible
         container runtimes (Docker and Podman).

         Successful operation across multiple OCI implementations provides
         objective evidence that the produced images conform to the
         interoperability expectations of the OCI Image Specification."
      }
    # @sbdl-end

  Rule: Host architecture
    # @sbdl-begin
      req-compat-0002 is requirement {
        custom:title is "[@-LINE]"
        description is
        "amp-devcontainer *SHALL* be compatible with both the x86-64 (AMD64) *and* AArch64 (ARM64)
        host architectures."
        remark is
        "Supporting both x86-64 and AArch64 has several advantages:\n\n

         - Increasing usability on a wide range of host machines, from PC hardware using the x86-64
           architecture to Apple Silicon using the AArch64 architecture\n
         - Unlocking the power efficiency of the AArch64 architecture, potentially reducing energy
           consumption and cost for metered ci-systems"
        custom:verification-type is "CI Verification Gate"
        custom:verification-rationale is
        "The build workflow verifies that each published image manifest contains both AMD64 and
         ARM64 images. Docker and Podman integration suites execute the resulting image on native
         runners for both architectures."
      }
    # @sbdl-end

  Rule: Integrated Development Environment (IDE)
    # @sbdl-begin
      req-compat-0003 is requirement {
        custom:title is "[@-LINE]"
        description is
        "amp-devcontainer *SHOULD* be compatible with [VS Code](https://code.visualstudio.com/)
         *and* [GitHub Codespaces](https://github.com/features/codespaces)."
        remark is
        "It should be possible to use amp-devcontainer and all of its features in both VS Code and
         GitHub Codespaces with minimal effort. Where minimal effort means: with the least amount of
         additional set-up, user intervention or configuration for all functionality that is
         provided by amp-devcontainer. Features and functions should work \"out-of-the-box\" without
         being overly opinionated."
      }
    # @sbdl-end

  Rule: GitHub Actions
    # @sbdl-begin
      req-compat-0004 is requirement {
        custom:title is "[@-LINE]"
        description is
        "amp-devcontainer *SHOULD* provide reusable build, test, and publish workflows through
         [GitHub Actions](https://github.com/features/actions) workflow_call interfaces."
        remark is
        "Seamless integration with GitHub Actions allows users to easily incorporate amp-devcontainer
         into their ci/cd workflows. This integration helps automate the build, test, and deployment
         processes, improving efficiency and reducing manual errors. By minimizing the need for
         additional configuration, users can quickly set up and start using amp-devcontainer in their
         GitHub Actions workflows, enhancing their overall development experience."
      }
    # @sbdl-end

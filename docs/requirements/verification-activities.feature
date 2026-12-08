Feature: Verification activities
  # @sbdl-begin
    customtype verification_activity is aspect {
      property:required is custom:title
      relation:required is requirement
      property:required is custom:verification-method
      property:required is custom:acceptance-criteria
    }

    insp-maint-0001 is verification_activity {
      custom:title is "Inspect automated update mechanisms"
      requirement is req-maint-0001
      custom:verification-method is "Inspection"
      custom:acceptance-criteria is
      "Review the dependency manifests, Dependabot configuration, and scheduled update workflows.
       Confirm maintained dependency sources are covered by automated update discovery or record
       the specific exception."
    }

    insp-maint-0002 is verification_activity {
      custom:title is "Inspect consumer update support"
      requirement is req-maint-0002
      custom:verification-method is "Inspection"
      custom:acceptance-criteria is
      "Confirm Dependabot is configured for the devcontainers ecosystem on a weekly schedule and
       that published image references can be updated through the resulting dependency update."
    }

    insp-maint-0004 is verification_activity {
      custom:title is "Inspect architectural decision records"
      requirement is req-maint-0004
      custom:verification-method is "Inspection"
      custom:acceptance-criteria is
      "Confirm docs/adr contains numbered MADR records and review architecture-changing changes
       for a linked decision record when the change introduces or revises a project-level decision."
    }
  # @sbdl-end

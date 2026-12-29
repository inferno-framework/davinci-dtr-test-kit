require_relative '../interaction/visual_inspection'
require_relative 'returned_coverage_information'

module DaVinciDTRTestKit
  class DTRFullEHRV220CoverageInformationInspectDisplayTest < Inferno::Test
    include VisualInspection
    include ReturnedCoverageInformation

    id :dtr_full_ehr_v220_coverage_information_inspect_display
    title 'Coverage information is shown with the order'
    description %(
      When a final QuestionnaireResponse includes a coverage-information extension, the DTR client must
      [associate](https://hl7.org/fhir/us/davinci-dtr/2.2.0/en/specification.html#ci-c-spec-46) it with
      the relevant Appointment, Encounter, and/or Request resources and make it available to users for
      viewing. When the EHR stores the completed QuestionnaireResponse, it must also
      [propagate](https://hl7.org/fhir/us/davinci-dtr/2.2.0/en/specification.html#ci-c-spec-154) the
      extension to the non-Coverage resources in the QuestionnaireResponse's `context` extension.

      Inferno added a coverage-information extension to the completed QuestionnaireResponse it returned,
      and its `context` extension references the order from the `$questionnaire-package` request. Inferno
      cannot see the EHR's records or what it displays, so the tester saves the response, opens the order,
      and inspects the coverage information shown with it. The test is skipped if Inferno did not return
      a completed QuestionnaireResponse with coverage information.
    )
    flag_as_visual_inspection
    verifies_requirements 'hl7.fhir.us.davinci-dtr_2.2.0@spec-46',
                          'hl7.fhir.us.davinci-dtr_2.2.0@spec-154'

    output :inspect_true_url
    output :inspect_false_url

    run do
      skip_if returned_coverage_information.blank?,
              'Inferno did not return a completed QuestionnaireResponse with coverage information, so there is ' \
              'nothing to inspect. Complete the Coverage Information Questionnaire so that Inferno returns it.'

      wait_for_visual_inspection(
        instructions: <<~INSTRUCTIONS,
          1. If the DTR client did not save the completed Coverage Information Questionnaire response to the
             EHR when the form was completed, save it.
          2. In the EHR, open the order that DTR was launched for.
        INSTRUCTIONS
        confirm: <<~CONFIRM
          - The order shows the coverage information Inferno returned on the completed QuestionnaireResponse,
            including:
          #{coverage_information_details}
        CONFIRM
      )
    end
  end
end

require_relative '../interaction/visual_inspection'
require_relative 'returned_coverage_information'

module DaVinciDTRTestKit
  class DTRFullEHRV220CoverageInformationInspectFlagInvalidTest < Inferno::Test
    include VisualInspection
    include ReturnedCoverageInformation

    id :dtr_full_ehr_v220_coverage_information_inspect_flag_invalid
    title 'Prior authorization number can be flagged as not valid'
    description %(
      When an adaptive QuestionnaireResponse includes an unsolicited determination that authorization
      requirements have been satisfied, the EHR must
      [allow](https://hl7.org/fhir/us/davinci-dtr/2.2.0/en/specification.html#ci-c-spec-44) the clinician
      to flag the provided determination number as not valid, for example when they believe the
      determination was based on incorrect information.

      When the user asks for the prior authorization number to be issued, the coverage-information
      extension Inferno returns on the completed QuestionnaireResponse says that prior authorization is
      `satisfied` and includes the number in `satisfied-pa-id`. Inferno cannot see the EHR, so the tester
      flags that number as not valid and inspects the result. The test is skipped if Inferno did not return
      a prior authorization number, such as when the question asking whether to issue it was answered No.
    )
    flag_as_visual_inspection
    verifies_requirements 'hl7.fhir.us.davinci-dtr_2.2.0@spec-44'

    output :inspect_true_url
    output :inspect_false_url

    def prior_authorization_numbers
      returned_coverage_information.filter_map do |coverage_information|
        coverage_information_value(coverage_information, 'satisfied-pa-id')
      end.uniq
    end

    run do
      skip_if prior_authorization_numbers.blank?,
              'Inferno did not return a prior authorization number, so there is no determination to flag. ' \
              'Answer Yes when the Coverage Information Questionnaire asks whether the prior authorization ' \
              'number should be issued.'

      numbers = prior_authorization_numbers.map { |number| "`#{number}`" }.join(', ')
      wait_for_visual_inspection(
        instructions: <<~INSTRUCTIONS,
          In the EHR, flag the prior authorization number #{numbers} from the coverage information on the
          order as not valid.
        INSTRUCTIONS
        confirm: <<~CONFIRM
          - The DTR client lets the user flag the prior authorization number #{numbers} as not valid.
          - Once flagged, the coverage information on the order shows that the prior authorization number
            is not valid.
        CONFIRM
      )
    end
  end
end

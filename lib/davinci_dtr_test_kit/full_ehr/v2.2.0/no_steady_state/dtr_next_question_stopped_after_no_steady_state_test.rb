require_relative '../../../tags'
require_relative '../../../cross_suite/v2.2.0/questionnaire_helper'

module DaVinciDTRTestKit
  class DTRFullEHRV220NextQuestionStoppedAfterNoSteadyStateTest < Inferno::Test
    include QuestionnaireHelper

    # linkIds of the items in fixtures/no_steady_state/no_steady_state_next_question_template.json that
    # are calculated from each other and never reach a steady state. Inferno returns them once a
    # $next-question request has Final Value 3.
    NO_STEADY_STATE_LINK_IDS = ['no-steady-state-a', 'no-steady-state-b'].freeze

    id :dtr_full_ehr_v220_nq_stopped_after_no_steady_state
    title 'Client stops $next-question requests once no steady state can be reached'
    description %(
      The DTR IG [requires](https://hl7.org/fhir/us/davinci-dtr/2.2.0/en/specification.html#ci-c-spec-67)
      that, if dependencies are such that a steady state cannot be reached, the Questionnaire be treated
      as erroneous and attempts at automatic population end, with the user being informed.

      Inferno returns Value A and Value B, which are calculated from each other and never reach a steady
      state, in the response to the `$next-question` request that has Final Value 3. During this test,
      Inferno verifies that the client made no `$next-question` request after that response. Together with
      the previous test, this means the client made exactly two `$next-question` requests: the initial
      request and the one with the steady state of the first set of questions. The test is skipped if no
      response returned Value A and Value B.
    )

    verifies_requirements 'hl7.fhir.us.davinci-dtr_2.2.0@spec-67'

    def target_tags
      tags = [CLIENT_NEXT_TAG]
      tags << config.options[:dtr_workflow_tag] if config.options[:dtr_workflow_tag].present?

      tags
    end

    run do
      requests = load_tagged_requests(*target_tags).sort_by { |request| request.index.to_i }
      skip_if requests.blank?, 'A $next-question request must be made prior to running this test'

      loop_response_index = requests.index { |request| response_returned_no_steady_state_items?(request) }
      skip_if loop_response_index.nil?,
              'No $next-question response returned Value A and Value B, which Inferno only adds once a ' \
              '$next-question request has Final Value 3, so the client was never exposed to the error.'

      later_request_count = requests.length - loop_response_index - 1
      assert later_request_count.zero?,
             "The client made #{later_request_count} $next-question request(s) after Inferno returned Value A " \
             "and Value B in $next-question response #{loop_response_index + 1}. Clients must stop automatic " \
             'population once calculations can never reach a steady state.'

      pass "Inferno returned Value A and Value B in $next-question response #{loop_response_index + 1} and the " \
           'client made no further $next-question requests.'
    end

    def response_returned_no_steady_state_items?(request)
      return false unless request.status == 200

      questionnaire = contained_questionnaire_from_questionnaire_response(
        questionnaire_response_from_next_question_response(parsed_response(request))
      )
      return false if questionnaire.nil?

      nested_items(questionnaire.item).any? { |item| NO_STEADY_STATE_LINK_IDS.include?(item.linkId) }
    end

    def parsed_response(request)
      return nil if request.response_body.blank?

      FHIR.from_contents(request.response_body)
    rescue JSON::ParserError
      nil
    end

    def nested_items(items)
      Array.wrap(items).flat_map { |item| [item] + nested_items(item.item) }
    end
  end
end

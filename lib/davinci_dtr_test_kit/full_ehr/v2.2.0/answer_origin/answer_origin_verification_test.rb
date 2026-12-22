require_relative '../../../tags'
require_relative '../../../cross_suite/v2.2.0/questionnaire_helper'

module DaVinciDTRTestKit
  class DTRFullEHRV220AnswerOriginVerificationTest < Inferno::Test
    include QuestionnaireHelper

    id :dtr_full_ehr_v220_answer_origin_verification
    title 'Answers have the expected information-origin details'
    description %(
      When completing Questionnaires, DTR clients must record the source of each answer using the
      [information-origin](https://hl7.org/fhir/us/davinci-dtr/2.2.0/en/StructureDefinition-information-origin.html)
      extension, which includes the ability to distinguish between answers that were manually entered,
      pre-populated, and pre-populated but manually changed.

      During this test, Inferno verifies the information-origin extension on the answers to the three questions
      in Inferno's answer origin Questionnaire, using the QuestionnaireResponse the client sent on the
      $next-question request that Inferno marked `completed`:
      - **Last Name (don't change)** was pre-populated and left alone, so its source must be `auto-client`.
        This shows users are not required to change pre-populated answers.
      - **Preferred First Name (update)** was pre-populated and then changed, so its source must be `override`.
        This shows users can revise pre-populated answers.
      - **New Information (add details)** was not pre-populated and was typed in, so its source must be `manual`.

      The two answers the user entered (`override` and `manual`) must also have an `author` with a
      `practitioner` reference identifying the user.

      If the Questionnaire was not completed, this test fails, but Inferno still checks the answers in the
      most recent QuestionnaireResponse the client sent so the tester gets feedback on them.
    )
    verifies_requirements 'hl7.fhir.us.davinci-dtr_2.2.0@spec-132',
                          'hl7.fhir.us.davinci-dtr_2.2.0@spec-137'

    # The questions in Inferno's answer origin Questionnaire (fixtures/answer_origin) and what each answer
    # should show. Answers the user entered must name the user as their author (spec-137).
    EXPECTED_ANSWERS = [
      {
        link_id: 'last-name-do-not-change',
        text: "Last Name (don't change)",
        source: 'auto-client',
        author_required: false,
        reason: 'it is pre-populated with the patient\'s last name and should be left unchanged. If it was ' \
                'not pre-populated, make sure the Patient has a recorded last name'
      },
      {
        link_id: 'preferred-first-name-update',
        text: 'Preferred First Name (update)',
        source: 'override',
        author_required: true,
        reason: 'it is pre-populated with the patient\'s first name and should be changed by the user. If it ' \
                'was not pre-populated, make sure the Patient has a recorded first name'
      },
      {
        link_id: 'new-information-add',
        text: 'New Information (add details)',
        source: 'manual',
        author_required: true,
        reason: 'it is not pre-populated and should be filled in by the user'
      }
    ].freeze

    run do
      tags = [CLIENT_NEXT_TAG]
      tags << config.options[:dtr_workflow_tag] if config.options[:dtr_workflow_tag].present?
      requests = load_tagged_requests(*tags)
      assert requests.present?, 'No $next-question requests were made, so the Questionnaire was never completed.'

      completed_request = completed_next_question_request(requests)
      if completed_request.present?
        questionnaire_response = questionnaire_response_in_completed_request(completed_request)
      else
        # The Questionnaire wasn't completed, so this test fails, but the answers in the most recent
        # QuestionnaireResponse the client sent are still checked so the tester gets feedback on them.
        add_message('error',
                    'The Questionnaire was not completed: no $next-question request resulted in a completed ' \
                    'QuestionnaireResponse. Any other messages describe the answers in the most recent ' \
                    'QuestionnaireResponse the client sent.')
        _request, request_resource =
          parsed_operation_bodies(requests, body: :request_body).reverse.find do |_request, resource|
            questionnaire_response_from_next_question_request(resource).present?
          end
        questionnaire_response = questionnaire_response_from_next_question_request(request_resource)
        assert questionnaire_response.present?,
               'The Questionnaire was not completed, and no $next-question request contained a readable ' \
               'QuestionnaireResponse.'
      end

      answers = answers_by_link_id(questionnaire_response)
      EXPECTED_ANSWERS.each do |expected|
        answer = answers[expected[:link_id]]
        if answer.nil?
          add_message('error', "No answer to `#{expected[:text]}` (linkId `#{expected[:link_id]}`).")
          next
        end

        source = information_origin_part(answer, 'source')&.value
        if source.nil?
          add_message('error',
                      "The answer to `#{expected[:text]}` is missing an information-origin extension with a " \
                      "`source`. Its source should be `#{expected[:source]}` because #{expected[:reason]}.")
        elsif source != expected[:source]
          add_message('error',
                      "The answer to `#{expected[:text]}` has information-origin source `#{source}`, but it should " \
                      "be `#{expected[:source]}` because #{expected[:reason]}.")
        end

        next unless expected[:author_required]

        author_extension = information_origin_part(answer, 'author')
        practitioner_extension = author_extension&.extension&.find { |extension| extension.url == 'practitioner' }
        next unless practitioner_extension&.value.nil?

        add_message('error',
                    "The answer to `#{expected[:text]}` has no information-origin `author` with a `practitioner` " \
                    'reference identifying the user who entered it.')
      end

      assert_no_error_messages('Answer origins do not show the expected details. See Messages for details.')
    end
  end
end

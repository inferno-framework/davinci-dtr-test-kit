require 'davinci_dtr_test_kit/full_ehr/v2.2.0/standard/dtr_full_ehr_workflow_standard_group'

RSpec.describe DaVinciDTRTestKit::StandardQuestionnaireVisualInspection do # rubocop:disable RSpec/SpecFilePathFormat
  let(:suite_id) { 'dtr_full_ehr_v220' }
  let(:result) { repo_create(:result, test_session_id: test_session.id) }

  def package_response_body
    questionnaire = { resourceType: 'Questionnaire', status: 'active', url: 'http://example.org/Questionnaire/q',
                      item: [{ linkId: 'a', type: 'string' }] }
    {
      resourceType: 'Parameters',
      parameter: [{ name: 'packagebundle',
                    resource: { resourceType: 'Bundle', type: 'collection', entry: [{ resource: questionnaire }] } }]
    }.to_json
  end

  def create_qp_request(tags: [DaVinciDTRTestKit::QUESTIONNAIRE_PACKAGE_TAG], response_body: package_response_body)
    repo_create(
      :request,
      direction: 'incoming',
      url: '/custom/dtr_full_ehr_v220/fhir/Questionnaire/$questionnaire-package',
      test_session_id: test_session.id,
      result:,
      response_body:,
      tags:,
      status: 200
    )
  end

  {
    DaVinciDTRTestKit::DTRFullEHRV220StandardInspectPopulationTest =>
      [['hl7.fhir.us.davinci-dtr_2.2.0@spec-62'], 'offers the patient\'s given names as candidates'],
    DaVinciDTRTestKit::DTRFullEHRV220StandardInspectCalculationTest =>
      [['hl7.fhir.us.davinci-dtr_2.2.0@spec-62', 'hl7.fhir.us.davinci-dtr_2.2.0@spec-150'],
       'replace the answer by typing in a different first name'],
    DaVinciDTRTestKit::DTRFullEHRV220StandardInspectEnableWhenTest =>
      [['hl7.fhir.us.davinci-dtr_2.2.0@spec-150'], 'answer **Add a Comment?** with yes, then no, then yes again'],
    DaVinciDTRTestKit::DTRFullEHRV220StandardInspectCompletionTest =>
      [%w[spec-16 spec-142 spec-143 spec-144 spec-145].map { |id| "hl7.fhir.us.davinci-dtr_2.2.0@#{id}" },
       'cannot be marked as complete until the comment has at least 5 characters']
  }.each do |test_class, (requirements, message_excerpt)|
    describe test_class do
      it 'is flagged as a visual inspection that verifies its requirements' do
        expect(test_class.visual_inspection?).to be(true)
        expect(test_class.attestation?).to be(false)
        expect(test_class.verifies_requirements).to eq(requirements)
      end

      it 'waits for the tester to report whether the DTR client behaves as expected' do
        create_qp_request

        result = run(test_class)

        expect(result.result).to eq('wait')
        expect(result.result_message).to start_with('**Visual Inspection**:')
        expect(result.result_message).to include(message_excerpt)
        expect(result.result_message).to include('Inspect the DTR client and confirm that:')
        expect(result.result_message)
          .to match(%r{\[Click here\]\(\S+/resume_pass\?token=\h+\) if the DTR client behaves as expected\.})
        expect(result.result_message)
          .to match(%r{\[Click here\]\(\S+/resume_fail\?token=\h+\) if the DTR client does \*\*not\*\* behave})
      end

      it 'gives the tester 10 minutes to inspect the form' do
        create_qp_request

        result = run(test_class)

        wait_timeout = Inferno::Repositories::TestRuns.new.find(result.test_run_id).wait_timeout
        expect(wait_timeout).to be_within(60).of(Time.now + 600)
      end

      it 'skips when the Questionnaire Package request did not return a Questionnaire' do
        create_qp_request(response_body: FHIR::OperationOutcome.new(
          issue: [{ severity: 'error', code: 'invalid' }]
        ).to_json)

        result = run(test_class)

        expect(result.result).to eq('skip')
        expect(result.result_message).to eq('No Questionnaire Package requests returned a Questionnaire.')
      end

      it 'skips when no Questionnaire Package request returned a Questionnaire' do
        result = run(test_class)

        expect(result.result).to eq('skip')
        expect(result.result_message).to eq('No Questionnaire Package requests returned a Questionnaire.')
      end

      it 'only considers requests tagged for the configured workflow' do
        scoped_test_class = Class.new(test_class) do
          id "scoped_#{test_class.id}_spec_test"
          config options: { dtr_workflow_tag: 'static' }
        end
        tests_repo = Inferno::Repositories::Tests.new
        tests_repo.insert(scoped_test_class) unless tests_repo.exists?(scoped_test_class.id.to_s)
        create_qp_request(tags: [DaVinciDTRTestKit::QUESTIONNAIRE_PACKAGE_TAG, 'other_workflow'])

        result = run(scoped_test_class)

        expect(result.result).to eq('skip')
      end
    end
  end
end

require 'davinci_dtr_test_kit/full_ehr/v2.2.0/standard/dtr_full_ehr_workflow_standard_group'

RSpec.describe DaVinciDTRTestKit::StandardQuestionnaireAttestation do # rubocop:disable RSpec/SpecFilePathFormat
  let(:suite_id) { 'dtr_full_ehr_v220' }
  let(:result) { repo_create(:result, test_session_id: test_session.id) }

  def create_qp_request(tags: [DaVinciDTRTestKit::QUESTIONNAIRE_PACKAGE_TAG])
    questionnaire = { resourceType: 'Questionnaire', status: 'active', url: 'http://example.org/Questionnaire/q',
                      item: [{ linkId: 'a', type: 'string' }] }
    response_body = {
      resourceType: 'Parameters',
      parameter: [{ name: 'packagebundle',
                    resource: { resourceType: 'Bundle', type: 'collection', entry: [{ resource: questionnaire }] } }]
    }.to_json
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
    DaVinciDTRTestKit::DTRFullEHRV220StandardExpressionPopulationAttestationTest =>
      [['hl7.fhir.us.davinci-dtr_2.2.0@spec-62'], 'populated using its `candidateExpression`'],
    DaVinciDTRTestKit::DTRFullEHRV220StandardValidationFlaggedAttestationTest =>
      [['hl7.fhir.us.davinci-dtr_2.2.0@spec-142', 'hl7.fhir.us.davinci-dtr_2.2.0@spec-143'],
       'visually flagged the'],
    DaVinciDTRTestKit::DTRFullEHRV220StandardFormUpdatesAttestationTest =>
      [['hl7.fhir.us.davinci-dtr_2.2.0@spec-150'], 'was recalculated when a first name was chosen'],
    DaVinciDTRTestKit::DTRFullEHRV220StandardUserMarksCompleteAttestationTest =>
      [['hl7.fhir.us.davinci-dtr_2.2.0@spec-144', 'hl7.fhir.us.davinci-dtr_2.2.0@spec-145'],
       'did **not** mark']
  }.each do |test_class, (requirements, statement_excerpt)|
    describe test_class do
      it 'verifies its requirements' do
        expect(test_class.verifies_requirements).to eq(requirements)
      end

      it 'waits for a true or false attestation when a Questionnaire was returned' do
        create_qp_request

        result = run(test_class)

        expect(result.result).to eq('wait')
        expect(result.result_message).to include(statement_excerpt)
        expect(result.result_message)
          .to match(%r{\[Click here\]\(\S+/resume_pass\?token=\h+\) if the above statement is \*\*true\*\*})
        expect(result.result_message)
          .to match(%r{\[Click here\]\(\S+/resume_fail\?token=\h+\) if the above statement is \*\*false\*\*})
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

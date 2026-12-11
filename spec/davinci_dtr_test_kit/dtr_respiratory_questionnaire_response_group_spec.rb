RSpec.describe DaVinciDTRTestKit::DTRRespiratoryQuestionnaireResponseGroup, :request do
  # def app
  #   Inferno::Web.app
  # end

  let(:group) { Inferno::Repositories::TestGroups.new.find('dtr_resp_qr') }
  let(:suite_id) { :dtr_smart_app }
  let(:questionnaire_response_url) { "/custom/#{suite_id}/fhir/QuestionnaireResponse" }

  describe 'Behavior of questionnaire response save test' do
    let(:runnable) { group.tests.find { |test| test.id.to_s.end_with? 'qr_save' } }
    let(:results_repo) { Inferno::Repositories::Results.new }
    let(:client_id) { '1234' }

    it 'passes if questionnaire package POST request is received' do
      allow_any_instance_of(DaVinciDTRTestKit::URLs).to(
        receive(:questionnaire_response_url).and_return(questionnaire_response_url)
      )
      result = run(runnable, client_id:)
      expect(result.result).to eq('wait')

      encoded_client_id = Base64.strict_encode64("{\"inferno_client_id\":\"#{client_id}\"}").delete('=')
      header 'Authorization', "Bearer eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.#{encoded_client_id}"
      post(questionnaire_response_url, '')
      expect(last_response.created?).to be(true)
      expect(last_response.headers['Access-Control-Allow-Origin']).to eq('*')

      result = results_repo.find(result.id)
      expect(result.result).to eq('pass')
    end
  end

  describe 'Behavior of questionnaire response validation test' do
    let(:runnable) do
      group.tests.find do |test|
        test.id.to_s.end_with? 'dtr_qr_prepopulation'
      end
    end
    let(:request_body) do
      File.read(File.join(__dir__, '..', 'fixtures', 'questionnaire_response_conformant.json'))
    end

    it 'passes if questionnaire response pre-population is conformant' do
      allow_any_instance_of(DaVinciDTRTestKit::DTRQuestionnaireResponseValidation).to(
        receive(:validate_questionnaire_pre_population).and_return(nil)
      )

      repo_create(:request, name: 'questionnaire_response_save', url: questionnaire_response_url,
                            request_body:, test_session_id: test_session.id)

      result = run(runnable)
      expect(result.result).to eq('pass'), result.result_message
    end

    it 'fails if questionnaire response input parameters are nonconformant' do
      allow_any_instance_of(DaVinciDTRTestKit::DTRQuestionnaireResponseValidation).to(
        receive(:validate_questionnaire_pre_population).and_raise(Inferno::Exceptions::AssertionException)
      )

      repo_create(:request, name: 'questionnaire_response_save', request_body:, test_session_id: test_session.id)

      result = run(runnable)
      expect(result.result).to eq('fail')
    end
  end
end

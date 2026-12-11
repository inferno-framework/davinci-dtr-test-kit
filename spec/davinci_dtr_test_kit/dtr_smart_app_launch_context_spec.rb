RSpec.describe DaVinciDTRTestKit::MockAuthorization::TokenEndpoint, :request do # rubocop:disable RSpec/SpecFilePathFormat
  let(:suite_id) { :dtr_smart_app }
  let(:client_id) { 'ms_client' }
  let(:token_url) { "/custom/#{suite_id}#{DaVinciDTRTestKit::EHR_TOKEN_PATH}" }
  let(:patient_read_url) { "/custom/#{suite_id}/fhir/Patient/ms-patient" }
  let(:fhir_context) { [{ reference: 'Coverage/cov015' }, { reference: 'DeviceRequest/devreqe0470' }] }
  let(:ehr_bundle) do
    FHIR::Bundle.new(type: 'collection', entry: [{ resource: FHIR::Patient.new(id: 'ms-patient') }]).to_json
  end
  let(:ms_request_test) do
    Inferno::Repositories::TestGroups.new.find('dtr_smart_app_questionnaire_ms').tests
      .find { |test| test.id.to_s.end_with?('dtr_smart_app_ms_qp_request') }
  end

  let(:test_session) { repo_create(:test_session, test_suite_id: suite_id) }
  let(:session_data_repo) { Inferno::Repositories::SessionData.new }

  # from inferno core (spec/runnable_context.rb) since described class is not a Runnable
  def run(runnable, inputs = {})
    test_run_params = { test_session_id: test_session.id }.merge(runnable.reference_hash)
    test_run = Inferno::Repositories::TestRuns.new.create(test_run_params)
    inputs.each do |original_name, value|
      name = runnable.config.input_name(original_name).presence || original_name
      session_data_repo.save(test_session_id: test_session.id, name:, value:,
                             type: runnable.available_inputs[name.to_sym]&.type)
    end
    Inferno::TestRunner.new(test_session:, test_run:).run(runnable)
  end

  before do
    allow_any_instance_of(DaVinciDTRTestKit::URLs).to receive(:suite_id).and_return(suite_id)
  end

  def access_token(client)
    encoded = Base64.strict_encode64({ inferno_client_id: client }.to_json).delete('=')
    "eyJhbGciOiJub25lIn0.#{encoded}."
  end

  it 'gives the must support launch the patient and fhirContext from that group\'s inputs' do
    result = run(ms_request_test, client_id:, smart_app_launch: 'ehr', launch_uri: 'http://example.org/launch',
                                  custom_questionnaire_package_response: FHIR::Parameters.new.to_json,
                                  static_smart_patient_id: 'ms-patient',
                                  ms_static_smart_fhir_context: fhir_context.to_json)
    expect(result.result).to eq('wait'), result.result_message

    post(token_url, { grant_type: 'authorization_code', code: 'abc', client_id: })
    expect(last_response.status).to eq(200)
    body = JSON.parse(last_response.body)
    expect(body['patient']).to eq('ms-patient')
    expect(body['fhirContext']).to eq(fhir_context.map { |ref| ref.transform_keys(&:to_s) })
  end

  it 'serves the must support group\'s EHR bundle' do
    result = run(ms_request_test, client_id:, smart_app_launch: 'ehr', launch_uri: 'http://example.org/launch',
                                  custom_questionnaire_package_response: FHIR::Parameters.new.to_json,
                                  ms_static_ehr_bundle: ehr_bundle)
    expect(result.result).to eq('wait'), result.result_message

    header 'Authorization', "Bearer #{access_token(client_id)}"
    get(patient_read_url)
    expect(last_response.status).to eq(200)
    expect(JSON.parse(last_response.body)['id']).to eq('ms-patient')
  end
end

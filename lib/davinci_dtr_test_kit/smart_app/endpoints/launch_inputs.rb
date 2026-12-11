module DaVinciDTRTestKit
  # Names of the inputs that hold the SMART launch context (patient, fhirContext) and the EHR-available
  # resources for the test waiting on a SMART app. A test can name them with the config option
  # `launch_inputs` ({ patient_id:, fhir_context:, ehr_bundle: }); otherwise they are derived from
  # the test id: static_*, adaptive_* or resp_*.
  module LaunchInputs
    INPUT_SUFFIXES = {
      patient_id: 'smart_patient_id',
      fhir_context: 'smart_fhir_context',
      ehr_bundle: 'ehr_bundle'
    }.freeze

    def launch_input_name(test, kind)
      named = test.config.options[:launch_inputs]
      return named[kind] if named&.key?(kind)

      "#{launch_input_prefix(test)}_#{INPUT_SUFFIXES.fetch(kind)}"
    end

    def launch_input_prefix(test)
      if test.id.include?('static')
        'static'
      elsif test.id.include?('adaptive')
        'adaptive'
      else
        'resp'
      end
    end
  end
end

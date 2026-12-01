module Statistics
  class Overview
    def call
      facilities = HealthcareFacility.group(:active).count
      imports = FileImport.group(:status).count

      {
        facilities: {
          total: facilities.values.sum,
          active: facilities.fetch(true, 0),
          inactive: facilities.fetch(false, 0)
        },
        imports: {
          total: imports.values.sum,
          pending: imports.fetch("pending", 0),
          processing: imports.fetch("processing", 0),
          completed: imports.fetch("completed", 0),
          failed: imports.fetch("failed", 0)
        },
        measurements: {
          total: Measurement.count
        }
      }
    end
  end
end
